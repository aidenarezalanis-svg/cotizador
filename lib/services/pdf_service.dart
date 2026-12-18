import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../data/catalogo.dart';
import '../models/modelos.dart';
import '../widgets/comunes.dart';
import 'firebase_service.dart';

const _azul = PdfColor.fromInt(0xFF0037B0);
const _gris = PdfColor.fromInt(0xFF434655);
const _linea = PdfColor.fromInt(0xFFC4C5D7);
const _fondo = PdfColor.fromInt(0xFFF2F3FA);

/// Genera el PDF formal de la cotización.
Future<Uint8List> generarPdfCotizacion(
  Cotizacion c, {
  required String nombreCliente,
}) async {
  final doc = pw.Document(
    title: 'Cotización ${c.folio}',
    author: empresaNombre,
  );

  final fotos = <pw.ImageProvider>[];
  for (final url in c.photoUrls.take(3)) {
    final bytes = FirebaseService.desdeDataUrl(url);
    if (bytes != null) fotos.add(pw.MemoryImage(bytes));
  }

  pw.Widget etiqueta(String t) => pw.Text(
        t,
        style: const pw.TextStyle(fontSize: 8, color: _gris),
      );

  pw.Widget dato(String etiquetaTexto, String valor) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 4),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              width: 110,
              child: pw.Text(etiquetaTexto,
                  style: const pw.TextStyle(fontSize: 10, color: _gris)),
            ),
            pw.Expanded(
              child: pw.Text(valor, style: const pw.TextStyle(fontSize: 10)),
            ),
          ],
        ),
      );

  pw.TableRow fila(String concepto, String cantidad, String unitario,
          String importe,
          {bool encabezado = false}) {
    final estilo = pw.TextStyle(
      fontSize: 10,
      fontWeight: encabezado ? pw.FontWeight.bold : pw.FontWeight.normal,
      color: encabezado ? PdfColors.white : PdfColors.black,
    );
    pw.Widget celda(String t, {bool derecha = false}) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          child: pw.Text(t,
              style: estilo,
              textAlign: derecha ? pw.TextAlign.right : pw.TextAlign.left),
        );
    return pw.TableRow(
      decoration: encabezado ? const pw.BoxDecoration(color: _azul) : null,
      children: [
        celda(concepto),
        celda(cantidad, derecha: true),
        celda(unitario, derecha: true),
        celda(importe, derecha: true),
      ],
    );
  }

  pw.Widget total(String t, String v, {bool fuerte = false}) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.end,
        children: [
          pw.SizedBox(
            width: 120,
            child: pw.Text(t,
                style: pw.TextStyle(
                    fontSize: fuerte ? 12 : 10,
                    fontWeight:
                        fuerte ? pw.FontWeight.bold : pw.FontWeight.normal)),
          ),
          pw.SizedBox(
            width: 120,
            child: pw.Text(v,
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(
                    fontSize: fuerte ? 12 : 10,
                    fontWeight:
                        fuerte ? pw.FontWeight.bold : pw.FontWeight.normal)),
          ),
        ],
      );

  final dirigidoA = (c.ingresoContact?.trim().isNotEmpty ?? false)
      ? c.ingresoContact!
      : nombreCliente;

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.letter,
      margin: const pw.EdgeInsets.all(36),
      footer: (ctx) => pw.Column(children: [
        pw.Divider(color: _linea),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              c.elaboradoPor == null
                  ? 'Elaborada automáticamente por el Cotizador iFix · ${formatoFecha(c.creada)}'
                  : 'Elaborada por ${c.elaboradoPor} · ${formatoFecha(c.creada)}',
              style: const pw.TextStyle(fontSize: 8, color: _gris),
            ),
            pw.Text('Página ${ctx.pageNumber} de ${ctx.pagesCount}',
                style: const pw.TextStyle(fontSize: 8, color: _gris)),
          ],
        ),
      ]),
      build: (ctx) => [
        // Encabezado
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Container(
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: pw.BoxDecoration(
                color: _azul,
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Text('iFix',
                  style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold)),
            ),
            pw.SizedBox(width: 12),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(empresaNombre,
                      style: pw.TextStyle(
                          fontSize: 14, fontWeight: pw.FontWeight.bold)),
                  pw.Text('$empresaUbicacion · $empresaRfc',
                      style: const pw.TextStyle(fontSize: 9, color: _gris)),
                ],
              ),
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text('COTIZACIÓN',
                    style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: _azul)),
                pw.Text(c.folio,
                    style: pw.TextStyle(
                        fontSize: 12, fontWeight: pw.FontWeight.bold)),
                pw.Text('Fecha: ${formatoFecha(c.creada)}',
                    style: const pw.TextStyle(fontSize: 9, color: _gris)),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 18),

        // Dirigido a + servicio
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: _fondo,
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    etiqueta('DIRIGIDO A'),
                    pw.SizedBox(height: 4),
                    pw.Text(dirigidoA,
                        style: pw.TextStyle(
                            fontSize: 11, fontWeight: pw.FontWeight.bold)),
                    pw.Text(c.hospitalName,
                        style: const pw.TextStyle(fontSize: 10)),
                    pw.Text(c.ingresoAddress ?? c.city,
                        style: const pw.TextStyle(fontSize: 10)),
                    pw.Text(c.notificationEmail,
                        style: const pw.TextStyle(fontSize: 9, color: _gris)),
                  ],
                ),
              ),
            ),
            pw.SizedBox(width: 12),
            pw.Expanded(
              child: pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: _fondo,
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    etiqueta('SERVICIO'),
                    pw.SizedBox(height: 4),
                    pw.Text('${c.servicioLabel} · ${c.modalityLabel}',
                        style: pw.TextStyle(
                            fontSize: 11, fontWeight: pw.FontWeight.bold)),
                    pw.Text(c.equipmentName,
                        style: const pw.TextStyle(fontSize: 10)),
                    pw.Text('${c.brand} ${c.model}',
                        style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 14),

        // Justificación
        if (!c.esPreventivo) ...[
          etiqueta('JUSTIFICACIÓN / FALLA REPORTADA'),
          pw.SizedBox(height: 4),
          pw.Text(c.problemDescription,
              style: const pw.TextStyle(fontSize: 10)),
          pw.SizedBox(height: 14),
        ],

        // Desglose
        pw.Table(
          border: const pw.TableBorder(
            horizontalInside: pw.BorderSide(color: _linea, width: 0.5),
            bottom: pw.BorderSide(color: _linea, width: 0.5),
          ),
          columnWidths: const {
            0: pw.FlexColumnWidth(4),
            1: pw.FlexColumnWidth(1),
            2: pw.FlexColumnWidth(2),
            3: pw.FlexColumnWidth(2),
          },
          children: [
            fila('Concepto', 'Cant.', 'P. unitario', 'Importe',
                encabezado: true),
            fila(c.diagnosticConcept, '1', formatoMoneda(c.diagnosticPrice),
                formatoMoneda(c.diagnosticPrice)),
            fila(c.travelLabel, '1', formatoMoneda(c.travelPrice),
                formatoMoneda(c.travelPrice)),
          ],
        ),
        pw.SizedBox(height: 8),
        total('Subtotal', formatoMoneda(c.subtotal)),
        total('IVA (16 %)', formatoMoneda(c.iva)),
        pw.Divider(color: _linea),
        total('Total', formatoMoneda(c.total), fuerte: true),
        if (c.notaAsesor != null) ...[
          pw.SizedBox(height: 10),
          etiqueta('NOTA DEL ASESOR'),
          pw.SizedBox(height: 4),
          pw.Text(c.notaAsesor!, style: const pw.TextStyle(fontSize: 10)),
        ],
        pw.SizedBox(height: 16),

        // Condiciones
        pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _linea),
            borderRadius: pw.BorderRadius.circular(6),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              etiqueta('CONDICIONES'),
              pw.SizedBox(height: 6),
              dato('Moneda', 'Pesos mexicanos (MXN)'),
              dato('Vigencia',
                  '$vigenciaDias días a partir de la fecha de emisión. Precios del catálogo vigente; pueden cambiar después.'),
              dato('Forma de pago', condicionesPago),
              dato('Garantía', garantiaServicio),
              dato('Lugar de atención',
                  c.ingresoArea == null
                      ? '${c.hospitalName}, ${c.city}'
                      : '${c.ingresoArea} · ${c.hospitalName}'),
              pw.SizedBox(height: 4),
              etiqueta('CUENTAS BANCARIAS'),
              pw.SizedBox(height: 4),
              for (final cuenta in cuentasBancarias)
                pw.Text(cuenta, style: const pw.TextStyle(fontSize: 10)),
            ],
          ),
        ),

        if (fotos.isNotEmpty) ...[
          pw.SizedBox(height: 16),
          etiqueta('FOTOS DEL EQUIPO'),
          pw.SizedBox(height: 6),
          pw.Row(children: [
            for (final f in fotos)
              pw.Padding(
                padding: const pw.EdgeInsets.only(right: 8),
                child: pw.ClipRRect(
                  horizontalRadius: 4,
                  verticalRadius: 4,
                  child: pw.Image(f,
                      width: 110, height: 110, fit: pw.BoxFit.cover),
                ),
              ),
          ]),
        ],

        if (catalogoPreciosDemo) ...[
          pw.SizedBox(height: 16),
          pw.Text(
            'Documento de demostración: precios y datos bancarios de ejemplo.',
            style: const pw.TextStyle(fontSize: 8, color: _gris),
          ),
        ],
      ],
    ),
  );

  return doc.save();
}

/// Genera el PDF y abre el menú para descargarlo o compartirlo.
Future<void> compartirPdfCotizacion(
  Cotizacion c, {
  required String nombreCliente,
}) async {
  final bytes = await generarPdfCotizacion(c, nombreCliente: nombreCliente);
  await Printing.sharePdf(bytes: bytes, filename: 'Cotizacion_${c.folio}.pdf');
}
