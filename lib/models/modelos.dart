import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Modalidad de equipo (una partida de diagnóstico en el catálogo).
class Modalidad {
  const Modalidad({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.folioCode,
    required this.catalogCode,
    required this.concepto,
    required this.precioBase,
    required this.precioPreventivo,
    required this.autoQuote,
    required this.defaultEquipo,
    required this.defaultMarca,
    required this.defaultModelo,
    required this.defaultFalla,
  });

  /// Debe coincidir con el enum de `modalityId` en firestore.rules.
  final String id;
  final String label;
  final String subtitle;
  final IconData icon;

  /// Código de modalidad dentro del folio (TC, MR, MG...).
  final String folioCode;

  /// Código de la partida en el catálogo (DX-TC-01...).
  final String catalogCode;
  final String concepto;
  /// Precio del diagnóstico.
  final double precioBase;

  /// Precio del mantenimiento preventivo.
  final double precioPreventivo;

  /// false = "Otro": no hay cotización automática, la toma un asesor.
  final bool autoQuote;
  final String defaultEquipo;
  final String defaultMarca;
  final String defaultModelo;
  final String defaultFalla;
}

/// Sección del menú de Cotizaciones.
class SeccionCotizacion {
  const SeccionCotizacion({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.folioPrefix,
    required this.disponible,
    this.proximamente = '',
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;

  /// Prefijo de servicio en el folio (DX, MC, MP...).
  final String folioPrefix;
  final bool disponible;
  final String proximamente;
}

class Viaticos {
  const Viaticos(this.label, this.precio);
  final String label;
  final double precio;
}

class Totales {
  const Totales({
    required this.precioDiagnostico,
    required this.viaticosLabel,
    required this.viaticos,
    required this.subtotal,
    required this.iva,
    required this.total,
  });

  final double precioDiagnostico;
  final String viaticosLabel;
  final double viaticos;
  final double subtotal;
  final double iva;
  final double total;
}

/// Perfil del hospital: colección `users/{uid}`.
class Perfil {
  const Perfil({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.hospitalName,
    required this.notificationEmail,
    required this.city,
  });

  final String uid;
  final String email;
  final String displayName;
  final String hospitalName;
  final String notificationEmail;
  final String city;

  factory Perfil.fromMap(Map<String, dynamic> d) => Perfil(
        uid: '${d['uid'] ?? ''}',
        email: '${d['email'] ?? ''}',
        displayName: _leer(d['displayName']),
        hospitalName: _leer(d['hospitalName']),
        notificationEmail: '${d['notificationEmail'] ?? ''}',
        city: _leer(d['city']),
      );

  /// Las reglas de Firestore no aceptan textos vacíos: un dato opcional sin
  /// llenar se guarda así y se lee como ''.
  static const sinDato = 'Sin especificar';

  /// Incluye los textos de relleno que usaban las versiones anteriores.
  static const _rellenos = {sinDato, 'Mi hospital', 'Usuario iFix'};

  static String _leer(Object? v) {
    final t = '${v ?? ''}'.trim();
    return _rellenos.contains(t) ? '' : t;
  }

  bool get incompleto =>
      displayName.isEmpty || hospitalName.isEmpty || city.isEmpty;

  /// Nombre para correos y PDF; sin nombre, el hospital de la cotización.
  String nombrePara(Cotizacion c) =>
      displayName.isEmpty ? c.hospitalName : displayName;
}

/// Estatus de la cotización (mismos valores que firestore.rules).
class Estatus {
  static const generada = 'generada';
  static const pendienteAsesor = 'pendiente_asesor';
  static const aceptada = 'aceptada';
  static const confirmada = 'confirmada';
  static const cancelada = 'cancelada';
}

/// Cotización de diagnóstico: colección `quotes/{id}`.
class Cotizacion {
  const Cotizacion({
    required this.id,
    required this.ownerId,
    required this.folio,
    required this.serviceType,
    required this.modalityId,
    required this.modalityLabel,
    required this.equipmentName,
    required this.brand,
    required this.model,
    required this.problemDescription,
    required this.photoUrls,
    required this.hospitalName,
    required this.city,
    required this.notificationEmail,
    required this.diagnosticConcept,
    required this.diagnosticCode,
    required this.diagnosticPrice,
    required this.travelLabel,
    required this.travelPrice,
    required this.subtotal,
    required this.iva,
    required this.total,
    required this.status,
    required this.creada,
    this.actualizada,
    this.ingresoContact,
    this.telefonoContacto,
    this.ingresoAddress,
    this.ingresoArea,
    this.ingresoInstructions,
    this.elaboradoPor,
    this.notaAsesor,
  });

  final String id;
  final String ownerId;
  final String folio;

  /// 'diagnostico' o 'preventivo'.
  final String serviceType;
  final String modalityId;
  final String modalityLabel;
  final String equipmentName;
  final String brand;
  final String model;
  final String problemDescription;
  final List<String> photoUrls;
  final String hospitalName;
  final String city;
  final String notificationEmail;
  final String diagnosticConcept;
  final String diagnosticCode;
  final double diagnosticPrice;
  final String travelLabel;
  final double travelPrice;
  final double subtotal;
  final double iva;
  final double total;
  final String status;
  final DateTime creada;

  /// Último cambio; en una aceptada o confirmada, cuándo respondió el cliente.
  final DateTime? actualizada;
  final String? ingresoContact;

  /// Solo dígitos, con "+" si lleva lada de país. null en las cotizaciones
  /// anteriores, que lo traen (o no) dentro de [ingresoContact].
  final String? telefonoContacto;
  final String? ingresoAddress;
  final String? ingresoArea;
  final String? ingresoInstructions;

  /// Asesor de iFix que puso el precio (trazabilidad).
  final String? elaboradoPor;
  final String? notaAsesor;

  bool get esPreventivo => serviceType == 'preventivo';
  bool get esCorrectivo => serviceType == 'correctivo';

  String get servicioLabel => switch (serviceType) {
        'preventivo' => 'Mantenimiento preventivo',
        'correctivo' => 'Mantenimiento correctivo',
        _ => 'Diagnóstico',
      };

  String get servicioCorto => switch (serviceType) {
        'preventivo' => 'Preventivo',
        'correctivo' => 'Correctivo',
        _ => 'Diagnóstico',
      };

  /// Sin precio: lo tiene que poner un asesor, o se canceló antes de que lo
  /// pusiera. Deja de ser manual en cuanto se cotiza.
  bool get esManual => status == Estatus.pendienteAsesor || total <= 0;

  factory Cotizacion.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    double num0(Object? v) => (v is num) ? v.toDouble() : 0;
    String? opt(Object? v) => v == null ? null : '$v';
    final ts = d['createdAt'];
    final cambio = d['updatedAt'];
    return Cotizacion(
      id: doc.id,
      ownerId: '${d['ownerId'] ?? ''}',
      folio: '${d['folio'] ?? ''}',
      serviceType: '${d['serviceType'] ?? 'diagnostico'}',
      modalityId: '${d['modalityId'] ?? ''}',
      modalityLabel: '${d['modalityLabel'] ?? ''}',
      equipmentName: '${d['equipmentName'] ?? ''}',
      brand: '${d['brand'] ?? ''}',
      model: '${d['model'] ?? ''}',
      problemDescription: '${d['problemDescription'] ?? ''}',
      photoUrls: (d['photoUrls'] is List)
          ? (d['photoUrls'] as List).map((e) => '$e').toList()
          : const <String>[],
      hospitalName: '${d['hospitalName'] ?? ''}',
      city: '${d['city'] ?? ''}',
      notificationEmail: '${d['notificationEmail'] ?? ''}',
      diagnosticConcept: '${d['diagnosticConcept'] ?? ''}',
      diagnosticCode: '${d['diagnosticCode'] ?? ''}',
      diagnosticPrice: num0(d['diagnosticPrice']),
      travelLabel: '${d['travelLabel'] ?? ''}',
      travelPrice: num0(d['travelPrice']),
      subtotal: num0(d['subtotal']),
      iva: num0(d['iva']),
      total: num0(d['total']),
      status: '${d['status'] ?? Estatus.generada}',
      creada: ts is Timestamp ? ts.toDate() : DateTime.now(),
      actualizada: cambio is Timestamp ? cambio.toDate() : null,
      ingresoContact: opt(d['ingresoContact']),
      telefonoContacto: opt(d['telefonoContacto']),
      ingresoAddress: opt(d['ingresoAddress']),
      ingresoArea: opt(d['ingresoArea']),
      ingresoInstructions: opt(d['ingresoInstructions']),
      elaboradoPor: opt(d['elaboradoPor']),
      notaAsesor: opt(d['notaAsesor']),
    );
  }
}
