import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:http/http.dart' as http;

import '../data/catalogo.dart';
import '../data/precio.dart';
import '../models/modelos.dart';
import '../widgets/comunes.dart';

// ---------------------------------------------------------------------------
// Envío de la cotización por correo con EmailJS (sin servidor propio).
// Las credenciales NO van en el código: se leen al compilar desde env.json
// (no se sube al repo; copia env.example.json y llénalo con los datos de
// emailjs.com: Service ID, Template ID y Account → General → Public Key).
//   flutter run --dart-define-from-file=env.json
// ---------------------------------------------------------------------------
const String emailJsServiceId = String.fromEnvironment('EMAILJS_SERVICE_ID');
const String emailJsTemplateId = String.fromEnvironment('EMAILJS_TEMPLATE_ID');
const String emailJsPublicKey = String.fromEnvironment('EMAILJS_PUBLIC_KEY');

const String _errorCorreoSinConfigurar =
    'No se pudo enviar el correo; la cotización sí quedó guardada.';

bool get correoConfigurado =>
    emailJsServiceId.isNotEmpty &&
    emailJsTemplateId.isNotEmpty &&
    emailJsPublicKey.isNotEmpty;

/// Envía la cotización al correo de notificación.
/// Devuelve `null` si se envió, o el motivo si no.
Future<String?> enviarCotizacionPorCorreo(
  Cotizacion c, {
  required String nombreCliente,
}) async {
  if (!correoConfigurado) {
    final faltan = [
      if (emailJsServiceId.isEmpty) 'EMAILJS_SERVICE_ID',
      if (emailJsTemplateId.isEmpty) 'EMAILJS_TEMPLATE_ID',
      if (emailJsPublicKey.isEmpty) 'EMAILJS_PUBLIC_KEY',
    ];
    debugPrint('[correo] EmailJS sin configurar; faltan: ${faltan.join(', ')}. '
        'Compila con --dart-define-from-file=env.json');
    return _errorCorreoSinConfigurar;
  }

  String precio(double v) => formatoPrecio(v, decimales: true);

  final manual = c.esManual;
  final params = <String, String>{
    'to_email': c.notificationEmail,
    'to_name': nombreCliente,
    'folio': c.folio,
    'fecha': formatoFecha(c.creada),
    'servicio': '${c.servicioLabel} ${c.modalityLabel}',
    'equipo': c.equipmentName,
    'marca_modelo': '${c.brand} ${c.model}',
    'hospital': c.hospitalName,
    'ciudad': c.city,
    'problema': c.esPreventivo ? 'No aplica (preventivo)' : c.problemDescription,
    'concepto': c.diagnosticConcept,
    'precio': manual ? 'Por cotizar' : precio(c.diagnosticPrice),
    'viaticos_label': c.travelLabel,
    'viaticos': manual ? 'Por cotizar' : precio(c.travelPrice),
    'subtotal': manual ? 'Por cotizar' : precio(c.subtotal),
    'iva': manual ? 'Por cotizar' : precio(c.iva),
    'total': manual ? 'Un asesor te enviará el costo' : precio(c.total),
    'vigencia': '$vigenciaDias días',
    'condiciones': condicionesPago,
  };

  try {
    final r = await http
        .post(
          Uri.parse('https://api.emailjs.com/api/v1.0/email/send'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'service_id': emailJsServiceId,
            'template_id': emailJsTemplateId,
            'user_id': emailJsPublicKey,
            'template_params': params,
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (r.statusCode == 200) return null;
    return 'EmailJS respondió ${r.statusCode}: ${r.body}';
  } catch (e) {
    return 'No se pudo enviar el correo: $e';
  }
}
