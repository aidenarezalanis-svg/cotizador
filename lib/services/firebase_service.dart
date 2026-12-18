import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../config.dart';
import '../data/catalogo.dart';
import '../models/modelos.dart';

/// Datos que el registro deja listos para crear el perfil
/// en cuanto Firebase Auth confirma la sesión.
class DatosRegistro {
  const DatosRegistro({
    required this.nombre,
    required this.hospital,
    required this.ciudad,
  });
  final String nombre;
  final String hospital;
  final String ciudad;
}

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
  static final FirebaseService instance = FirebaseService._();

  /// Se llena al registrarse y se usa al crear el perfil.
  DatosRegistro? registroPendiente;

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

  // ---------------------------------------------------------------- Perfil

  /// Crea `users/{uid}` si no existe.
  Future<void> asegurarPerfil(User user) async {
    final ref = _users.doc(user.uid);
    final snap = await ref.get();
    if (snap.exists) return;

    final reg = registroPendiente;
    registroPendiente = null;
    final email = _corta(user.email ?? 'sin-correo@ifix.mx', 150);
    final nombre = reg?.nombre.trim().isNotEmpty == true
        ? reg!.nombre
        : (user.displayName ?? email.split('@').first);

    await ref.set({
      'uid': user.uid,
      'email': email,
      'displayName': _corta(nombre.isEmpty ? 'Usuario iFix' : nombre, 120),
      'hospitalName': _corta(
          reg?.hospital.trim().isNotEmpty == true ? reg!.hospital : 'Mi hospital',
          120),
      'notificationEmail': email,
      'city': _corta(
          reg?.ciudad.trim().isNotEmpty == true ? reg!.ciudad : 'Ciudad de México',
          120),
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
      'displayName': _corta(displayName, 120),
      'hospitalName': _corta(hospitalName, 120),
      'notificationEmail': _corta(notificationEmail, 150),
      'city': _corta(city, 120),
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

  /// Todas las cotizaciones (solo equipo interno).
  Stream<List<Cotizacion>> todasLasCotizaciones() => _quotes
          .orderBy('createdAt', descending: true)
          .limit(200)
          .snapshots()
          .map((s) => s.docs.map(Cotizacion.fromDoc).toList());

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
    required String ubicacion,
    required String lugarAtencion,
    required String instrucciones,
  }) =>
      _quotes.doc(id).update({
        'status': Estatus.confirmada,
        'hospitalName': _corta(hospital, 120),
        'ingresoContact': _corta(contacto, 120),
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
