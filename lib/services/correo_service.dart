import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/catalogo.dart';
import '../models/modelos.dart';
import '../widgets/comunes.dart';

// ---------------------------------------------------------------------------
// Envío de la cotización por correo con EmailJS (sin servidor propio).
// Pega aquí los 3 datos de tu cuenta de emailjs.com:
//   Email Services → Service ID
//   Email Templates → Template ID
//   Account → General → Public Key
// ---------------------------------------------------------------------------
const String emailJsServiceId = 'service_zjg3fl5';
const String emailJsTemplateId = 'template_pokta4u';
const String emailJsPublicKey = 'vIsYrXGGU_seYH17w';

bool get correoConfigurado =>
    !emailJsServiceId.startsWith('PEGA') &&
    !emailJsTemplateId.startsWith('PEGA') &&
    !emailJsPublicKey.startsWith('PEGA');

/// Envía la cotización al correo de notificación.
/// Devuelve `null` si se envió, o el motivo si no.
Future<String?> enviarCotizacionPorCorreo(
  Cotizacion c, {
  required String nombreCliente,
}) async {
  if (!correoConfigurado) return 'El envío por correo no está configurado.';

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
    'precio': manual ? 'Por cotizar' : formatoMoneda(c.diagnosticPrice),
    'viaticos_label': c.travelLabel,
    'viaticos': manual ? 'Por cotizar' : formatoMoneda(c.travelPrice),
    'subtotal': manual ? 'Por cotizar' : formatoMoneda(c.subtotal),
    'iva': manual ? 'Por cotizar' : formatoMoneda(c.iva),
    'total': manual ? 'Un asesor te enviará el costo' : formatoMoneda(c.total),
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
