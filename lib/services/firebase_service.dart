import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;

import '../config.dart';
import '../data/catalogo.dart';
import '../data/panel.dart';
import '../models/modelos.dart';

class EntradaCotizacion {
  const EntradaCotizacion({
    required this.seccion,
    required this.modalidad,
    required this.equipo,
    required this.marca,
    required this.modelo,
    required this.falla,
    required this.fotos,
    required this.hospital,
    required this.ciudad,
    required this.correo,
  });
  /// Diagnóstico o Preventivo.
  final SeccionCotizacion seccion;
  final Modalidad modalidad;
  final String equipo;
  final String marca;
  final String modelo;
  final String falla;

  /// Fotos como data URL (data:image/jpeg;base64,...), máximo 3.
  final List<String> fotos;
  final String hospital;
  final String ciudad;
  final String correo;
}

class FirebaseService {
  FirebaseService._();
  static FirebaseService _instance = FirebaseService._();
  static FirebaseService get instance => _instance;

  /// Permite probar las pantallas sin conectarse a Firebase.
  @visibleForTesting
  static set instance(FirebaseService s) => _instance = s;

  FirebaseAuth get auth => FirebaseAuth.instance;

  FirebaseFirestore get db => FirebaseFirestore.instanceFor(
        app: Firebase.app(),
        databaseId: firestoreDatabaseId,
      );

  CollectionReference<Map<String, dynamic>> get _users =>
      db.collection('users');
  CollectionReference<Map<String, dynamic>> get _quotes =>
      db.collection('quotes');
  CollectionReference<Map<String, dynamic>> get _contadores =>
      db.collection('contadores');

  static String _corta(String v, int max) {
    final t = v.trim();
    return t.length <= max ? t : t.substring(0, max);
  }

  static String _opcional(String v, int max) =>
      v.trim().isEmpty ? Perfil.sinDato : _corta(v, max);

  // ---------------------------------------------------------------- Perfil

  /// Crea `users/{uid}` si no existe.
  Future<void> asegurarPerfil(User user) async {
    final ref = _users.doc(user.uid);
    final snap = await ref.get();
    if (snap.exists) return;

    final email = _corta(user.email ?? 'sin-correo@ifix.mx', 150);

    // Nombre, hospital y ciudad son opcionales: se completan en Cuenta.
    await ref.set({
      'uid': user.uid,
      'email': email,
      'displayName': _opcional(user.displayName ?? '', 120),
      'hospitalName': Perfil.sinDato,
      'notificationEmail': email,
      'city': Perfil.sinDato,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<Perfil?> perfil(String uid) => _users.doc(uid).snapshots().map(
        (d) => d.exists ? Perfil.fromMap(d.data()!) : null,
      );

  Future<void> actualizarPerfil(
    String uid, {
    required String displayName,
    required String hospitalName,
    required String notificationEmail,
    required String city,
  }) {
    return _users.doc(uid).update({
      'displayName': _opcional(displayName, 120),
      'hospitalName': _opcional(hospitalName, 120),
      'notificationEmail': _corta(notificationEmail, 150),
      'city': _opcional(city, 120),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ----------------------------------------------------------- Cotizaciones

  Stream<List<Cotizacion>> misCotizaciones(String uid) => _quotes
          .where('ownerId', isEqualTo: uid)
          .limit(50)
          .snapshots()
          .map((s) {
        final lista = s.docs.map(Cotizacion.fromDoc).toList();
        lista.sort((a, b) => b.creada.compareTo(a.creada));
        return lista;
      });

  Stream<Cotizacion?> cotizacion(String id) => _quotes
      .doc(id)
      .snapshots()
      .map((d) => d.exists ? Cotizacion.fromDoc(d) : null);

  /// Consecutivo del folio con transacción: nunca se repite.
  /// Si falla (p. ej. reglas sin desplegar) usa la hora como respaldo.
  Future<String> _siguienteFolio(String base) async {
    final ref = _contadores.doc(base);
    try {
      final n = await db.runTransaction<int>((tx) async {
        final snap = await tx.get(ref);
        final actual = snap.exists
            ? ((snap.data()?['valor'] as num?)?.toInt() ?? 0)
            : 0;
        final siguiente = actual + 1;
        if (snap.exists) {
          tx.update(ref, {'valor': siguiente});
        } else {
          tx.set(ref, {'valor': siguiente});
        }
        return siguiente;
      });
      return folioConConsecutivo(base, n);
    } catch (_) {
      final t = DateTime.now();
      String dos(int v) => v.toString().padLeft(2, '0');
      return '$base-${dos(t.hour)}${dos(t.minute)}${dos(t.second)}';
    }
  }

  /// Crea la cotización y devuelve su id.
  Future<String> crearCotizacion(String uid, EntradaCotizacion e) async {
    final m = e.modalidad;
    final servicio = e.seccion.id;
    final preventivo = esPreventivo(servicio);
    final totales = calcularTotales(m, e.ciudad, servicio: servicio);
    final ahora = DateTime.now();
    final base = folioBase(
      servicio: e.seccion.folioPrefix,
      modalidad: m,
      hospital: e.hospital,
      fecha: ahora,
    );
    final folio = await _siguienteFolio(base);
    final id =
        'q_${ahora.millisecondsSinceEpoch}_${uid.substring(0, uid.length < 6 ? uid.length : 6)}';

    await _quotes.doc(id).set({
      'ownerId': uid,
      'folio': _corta(folio, 40),
      'serviceType': servicio,
      'modalityId': m.id,
      'modalityLabel': _corta(m.label, 60),
      'equipmentName': _corta(e.equipo, 120),
      'brand': _corta(e.marca, 80),
      'model': _corta(e.modelo, 80),
      'problemDescription': _corta(
          e.falla.trim().isEmpty && preventivo
              ? 'Mantenimiento preventivo programado'
              : e.falla,
          1000),
      'photoUrls': preventivo ? <String>[] : e.fotos.take(3).toList(),
      'hospitalName': _corta(e.hospital, 120),
      'city': _corta(e.ciudad, 120),
      'notificationEmail': _corta(e.correo, 150),
      'diagnosticConcept': _corta(conceptoServicio(m, servicio), 120),
      'diagnosticCode': _corta(codigoServicio(m, servicio), 30),
      'diagnosticPrice': totales.precioDiagnostico,
      'travelLabel': _corta(totales.viaticosLabel, 120),
      'travelPrice': totales.viaticos,
      'subtotal': totales.subtotal,
      'iva': totales.iva,
      'total': totales.total,
      'status': cotizaAutomatico(m, servicio)
          ? Estatus.generada
          : Estatus.pendienteAsesor,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return id;
  }

  // ------------------------------------------------------------ Panel iFix

  /// true si el usuario tiene documento en `admins/{uid}`.
  /// Las reglas solo dejan leer el propio documento.
  Future<bool> esAdmin(String uid) async {
    try {
      final d = await db.collection('admins').doc(uid).get();
      if (!d.exists) {
        debugPrint('[esAdmin] uid=$uid db=${db.databaseId}: doc no existe '
            '(admins/$uid)');
      }
      return d.exists;
    } catch (e) {
      debugPrint('[esAdmin] uid=$uid db=${db.databaseId}: error al leer '
          'admins/$uid -> $e');
      return false;
    }
  }

  /// Cuántas cotizaciones carga [todasLasCotizaciones] como máximo.
  static const int limiteRecientes = 200;

  /// Las cotizaciones más recientes (solo equipo interno).
  Stream<List<Cotizacion>> todasLasCotizaciones() => _quotes
          .orderBy('createdAt', descending: true)
          .limit(limiteRecientes)
          .snapshots()
          .map((s) => s.docs.map(Cotizacion.fromDoc).toList());

  /// TODAS las pendientes de asesor, sin límite, de la más antigua a la más
  /// nueva. Se ordenan aquí y no con orderBy: así Firestore no exige crear un
  /// índice compuesto (status + createdAt).
  Stream<List<Cotizacion>> pendientesDeAsesor() => _quotes
          .where('status', isEqualTo: Estatus.pendienteAsesor)
          .snapshots()
          .map((s) => s.docs.map(Cotizacion.fromDoc).toList()
            ..sort((a, b) => a.creada.compareTo(b.creada)));

  /// Conteos reales con count(), sin descargar las cotizaciones. Falta
  /// "Por cotizar" a propósito: sale de [pendientesDeAsesor], en vivo.
  ///
  /// NOTA: "Confirmadas este mes" y su monto no salen de aquí. Contar o sumar
  /// por estatus Y fecha (status + updatedAt) exige un índice compuesto en
  /// Firestore; mientras no exista, se calculan con las cotizaciones cargadas.
  Future<Map<FiltroPanel, int>> contarCotizaciones() async {
    Future<int> contar(Query<Map<String, dynamic>> q) async =>
        (await q.count().get()).count ?? 0;
    final [esperando, confirmadas, canceladas, todas] = await Future.wait([
      contar(_quotes.where('status', isEqualTo: Estatus.generada)),
      contar(_quotes.where('status',
          whereIn: [Estatus.aceptada, Estatus.confirmada])),
      contar(_quotes.where('status', isEqualTo: Estatus.cancelada)),
      contar(_quotes),
    ]);
    return {
      FiltroPanel.esperando: esperando,
      FiltroPanel.confirmadas: confirmadas,
      FiltroPanel.canceladas: canceladas,
      FiltroPanel.todas: todas,
    };
  }

  Future<Cotizacion?> obtenerCotizacion(String id) async {
    final d = await _quotes.doc(id).get();
    return d.exists ? Cotizacion.fromDoc(d) : null;
  }

  /// El asesor pone precio a una solicitud en revisión.
  Future<void> cotizarComoAsesor(
    String id, {
    required double precio,
    required String viaticosLabel,
    required double viaticos,
    required String elaboradoPor,
    String? nota,
  }) {
    final subtotal = precio + viaticos;
    final iva = (subtotal * ivaTasa * 100).roundToDouble() / 100;
    final total = ((subtotal + iva) * 100).roundToDouble() / 100;
    return _quotes.doc(id).update({
      'diagnosticPrice': precio,
      'travelLabel': _corta(viaticosLabel, 120),
      'travelPrice': viaticos,
      'subtotal': subtotal,
      'iva': iva,
      'total': total,
      'status': Estatus.generada,
      'elaboradoPor': _corta(elaboradoPor, 120),
      if (nota != null && nota.trim().isNotEmpty)
        'notaAsesor': _corta(nota, 1000),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> aceptar(String id) => _quotes.doc(id).update({
        'status': Estatus.aceptada,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> cancelar(String id) => _quotes.doc(id).update({
        'status': Estatus.cancelada,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> confirmarIngreso(
    String id, {
    required String hospital,
    required String contacto,
    required String telefono,
    required String ubicacion,
    required String lugarAtencion,
    required String instrucciones,
  }) =>
      _quotes.doc(id).update({
        'status': Estatus.confirmada,
        'hospitalName': _corta(hospital, 120),
        'ingresoContact': _corta(contacto, 120),
        'telefonoContacto': telefono,
        'ingresoAddress': _corta(ubicacion, 200),
        'ingresoArea': _corta(lugarAtencion, 150),
        'ingresoInstructions': _corta(instrucciones, 1000),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  // ------------------------------------------------------------------ Fotos

  /// Límite de las reglas: 120 000 caracteres por foto.
  static const int maxCaracteresFoto = 118000;

  static String aDataUrl(Uint8List bytes) =>
      'data:image/jpeg;base64,${base64Encode(bytes)}';

  static Uint8List? desdeDataUrl(String url) {
    if (!url.startsWith('data:')) return null;
    final coma = url.indexOf(',');
    if (coma < 0) return null;
    try {
      return base64Decode(url.substring(coma + 1));
    } catch (_) {
      return null;
    }
  }
}
