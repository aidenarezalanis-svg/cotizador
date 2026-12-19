import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/catalogo.dart';
import '../models/modelos.dart';
import '../services/correo_service.dart';
import '../services/firebase_service.dart';
import '../services/pdf_service.dart';
import '../theme.dart';
import '../widgets/comunes.dart';

/// Panel iFix: detalle de una cotización y, si está en revisión,
/// el formulario para que el asesor ponga el precio y la envíe.
class PanelDetalleScreen extends StatefulWidget {
  const PanelDetalleScreen({
    super.key,
    required this.cotizacionId,
    required this.asesor,
  });
  final String cotizacionId;
  final Perfil asesor;

  @override
  State<PanelDetalleScreen> createState() => _PanelDetalleScreenState();
}

class _PanelDetalleScreenState extends State<PanelDetalleScreen> {
  late final Stream<Cotizacion?> _stream =
      FirebaseService.instance.cotizacion(widget.cotizacionId);

  final _form = GlobalKey<FormState>();
  final _precio = TextEditingController();
  final _viaticosLabel = TextEditingController();
  final _viaticos = TextEditingController();
  final _nota = TextEditingController();
  bool _prellenado = false;
  bool _enviando = false;

  @override
  void dispose() {
    for (final c in [_precio, _viaticosLabel, _viaticos, _nota]) {
      c.dispose();
    }
    super.dispose();
  }

  double _num(String t) =>
      double.tryParse(t.replaceAll(',', '').replaceAll(r'$', '').trim()) ?? 0;

  void _prellenar(Cotizacion c) {
    if (_prellenado) return;
    _prellenado = true;
    final v = calcularViaticos(c.city);
    _viaticosLabel.text = v.label;
    _viaticos.text = v.precio.toStringAsFixed(0);
  }

  Future<void> _enviar(Cotizacion c) async {
    if (!_form.currentState!.validate()) return;
    setState(() => _enviando = true);
    final svc = FirebaseService.instance;
    try {
      await svc.cotizarComoAsesor(
        c.id,
        precio: _num(_precio.text),
        viaticosLabel: _viaticosLabel.text,
        viaticos: _num(_viaticos.text),
        elaboradoPor:
            '${widget.asesor.displayName.isEmpty ? 'Equipo iFix' : widget.asesor.displayName} (${widget.asesor.email})',
        nota: _nota.text,
      );
      final actualizada = await svc.obtenerCotizacion(c.id);
      String? errorCorreo;
      if (actualizada != null && correoConfigurado) {
        errorCorreo = await enviarCotizacionPorCorreo(
          actualizada,
          nombreCliente: actualizada.hospitalName,
        );
      }
      if (!mounted) return;
      mostrarMensaje(
        context,
        errorCorreo == null
            ? 'Cotización enviada al cliente.'
            : 'Cotización guardada, pero el correo falló: $errorCorreo',
        error: errorCorreo != null,
      );
    } catch (e) {
      if (mounted) {
        mostrarMensaje(context, mensajeAmigable(e, 'No pudimos guardar la cotización'), error: true);
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Widget _formularioPrecio(Cotizacion c) {
    _prellenar(c);
    final precio = _num(_precio.text);
    final viaticos = _num(_viaticos.text);
    final subtotal = precio + viaticos;
    final iva = (subtotal * ivaTasa * 100).roundToDouble() / 100;
    final total = subtotal + iva;
    final numeros = [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
    ];
    String? positivo(String? v) =>
        (v == null || _num(v) <= 0) ? 'Escribe un monto mayor a 0' : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const TituloSeccion('Cotizar esta solicitud'),
              Text(c.diagnosticConcept,
                  style: const TextStyle(color: IfixColors.onSurfaceVariant)),
              const SizedBox(height: 12),
              TextFormField(
                controller: _precio,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: numeros,
                decoration: const InputDecoration(
                  labelText: 'Precio del servicio (MXN, sin IVA)',
                  prefixText: r'$ ',
                ),
                validator: positivo,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _viaticosLabel,
                decoration:
                    const InputDecoration(labelText: 'Concepto de viáticos'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Campo obligatorio' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _viaticos,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: numeros,
                decoration: const InputDecoration(
                  labelText: 'Viáticos (MXN)',
                  prefixText: r'$ ',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nota,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Nota para el cliente (opcional)',
                  hintText: 'Refacciones incluidas, tiempo estimado, alcance...',
                ),
              ),
              const SizedBox(height: 12),
              FilaDato('Subtotal', formatoMoneda(subtotal)),
              FilaDato('IVA (16 %)', formatoMoneda(iva)),
              const Divider(),
              FilaDato('Total', formatoMoneda(total), fuerte: true),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _enviando ? null : () => _enviar(c),
                icon: _enviando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send),
                label: const Text('Enviar cotización al cliente'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<Cotizacion?>(
        stream: _stream,
        builder: (context, snap) {
          final c = snap.data;
          if (snap.hasError) {
            return Scaffold(
              appBar: AppBar(title: const Text('Panel iFix')),
              body: Center(child: Text('Error: ${snap.error}')),
            );
          }
          if (c == null) {
            return Scaffold(
              appBar: AppBar(title: const Text('Panel iFix')),
              body: const Center(child: CircularProgressIndicator()),
            );
          }
          final enRevision = c.status == Estatus.pendienteAsesor;

          return Scaffold(
            appBar: AppBar(
              title: Text(c.folio),
              actions: [
                if (!c.esManual)
                  IconButton(
                    tooltip: 'Descargar PDF',
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    onPressed: () => compartirPdfCotizacion(
                      c,
                      nombreCliente: c.ingresoContact ?? c.hospitalName,
                    ),
                  ),
              ],
            ),
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Contenedor(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(
                                child: SelectableText(
                                  c.folio,
                                  style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700),
                                ),
                              ),
                              EstadoChip(c.status),
                            ]),
                            Text('Recibida el ${formatoFecha(c.creada)}',
                                style: const TextStyle(
                                    fontSize: 12,
                                    color: IfixColors.onSurfaceVariant)),
                            const Divider(height: 24),
                            const TituloSeccion('Cliente'),
                            FilaDato('Hospital', c.hospitalName),
                            FilaDato('Ubicación', c.city),
                            FilaDato('Correo', c.notificationEmail),
                            const SizedBox(height: 8),
                            const TituloSeccion('Solicitud'),
                            FilaDato('Servicio',
                                '${c.servicioLabel} ${c.modalityLabel}'),
                            FilaDato('Equipo', c.equipmentName),
                            FilaDato('Marca / modelo', '${c.brand} ${c.model}'),
                            if (!c.esPreventivo) ...[
                              const SizedBox(height: 6),
                              const Text('Falla reportada',
                                  style: TextStyle(
                                      color: IfixColors.onSurfaceVariant)),
                              Text(c.problemDescription),
                            ],
                            if (c.photoUrls.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Wrap(spacing: 8, runSpacing: 8, children: [
                                for (final f in c.photoUrls)
                                  FotoDataUrl(f, size: 96, ampliable: true),
                              ]),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (enRevision)
                      _formularioPrecio(c)
                    else
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const TituloSeccion('Cotización'),
                              FilaDato(c.diagnosticConcept,
                                  formatoMoneda(c.diagnosticPrice)),
                              FilaDato(
                                  c.travelLabel, formatoMoneda(c.travelPrice)),
                              FilaDato('IVA (16 %)', formatoMoneda(c.iva)),
                              const Divider(),
                              FilaDato('Total', formatoMoneda(c.total),
                                  fuerte: true),
                              const SizedBox(height: 8),
                              Text(
                                c.elaboradoPor == null
                                    ? 'Elaborada automáticamente con el catálogo'
                                    : 'Elaborada por ${c.elaboradoPor}',
                                style: const TextStyle(
                                    fontSize: 12,
                                    color: IfixColors.onSurfaceVariant),
                              ),
                              if (c.notaAsesor != null) ...[
                                const SizedBox(height: 6),
                                Text('Nota: ${c.notaAsesor}'),
                              ],
                            ],
                          ),
                        ),
                      ),
                    if (c.status == Estatus.confirmada) ...[
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const TituloSeccion('Datos de ingreso'),
                              FilaDato('Contacto', c.ingresoContact ?? '—'),
                              FilaDato('Ubicación', c.ingresoAddress ?? '—'),
                              FilaDato(
                                  'Lugar de atención', c.ingresoArea ?? '—'),
                              const SizedBox(height: 4),
                              const Text('Instrucciones',
                                  style: TextStyle(
                                      color: IfixColors.onSurfaceVariant)),
                              Text(c.ingresoInstructions ?? '—'),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          );
        },
      );
}
