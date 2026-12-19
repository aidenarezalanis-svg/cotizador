import 'package:flutter/material.dart';

import '../data/catalogo.dart';
import '../data/contacto.dart';
import '../models/modelos.dart';
import '../services/correo_service.dart';
import '../services/firebase_service.dart';
import '../services/pdf_service.dart';
import '../theme.dart';
import '../widgets/comunes.dart';
import 'ingreso_screen.dart';

/// Detalle de la cotización: desglose y la decisión de seguir o cancelar.
class DetalleScreen extends StatefulWidget {
  const DetalleScreen({
    super.key,
    required this.cotizacionId,
    required this.perfil,
    this.recienCreada = false,
  });
  final String cotizacionId;
  final Perfil perfil;
  final bool recienCreada;

  @override
  State<DetalleScreen> createState() => _DetalleScreenState();
}

class _DetalleScreenState extends State<DetalleScreen> {
  late final Stream<Cotizacion?> _stream =
      FirebaseService.instance.cotizacion(widget.cotizacionId);
  bool _ocupado = false;

  /// null = sin intento; 'enviando'; 'enviado'; otro texto = error.
  String? _correo;

  Future<void> _enviarCorreo(Cotizacion c) async {
    setState(() => _correo = 'enviando');
    final error =
        await enviarCotizacionPorCorreo(c, nombreCliente: widget.perfil.nombrePara(c));
    if (!mounted) return;
    setState(() => _correo = error ?? 'enviado');
    mostrarMensaje(
      context,
      error == null
          ? 'Te la enviamos a ${c.notificationEmail}'
          : 'No pudimos mandar el correo ahorita. Tu cotización sigue guardada aquí; inténtalo en un momento.',
      error: error != null,
    );
  }

  Future<void> _pdf(Cotizacion c) async {
    try {
      await compartirPdfCotizacion(c, nombreCliente: widget.perfil.nombrePara(c));
    } catch (e) {
      if (mounted) {
        mostrarMensaje(context, mensajeAmigable(e, 'No pudimos generar el PDF'),
            error: true);
      }
    }
  }

  Future<void> _seguir(Cotizacion c) async {
    setState(() => _ocupado = true);
    try {
      if (c.status == Estatus.generada) {
        await FirebaseService.instance.aceptar(c.id);
      }
      if (!mounted) return;
      final confirmado = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => IngresoScreen(cotizacion: c, perfil: widget.perfil),
        ),
      );
      if (confirmado == true && mounted) {
        mostrarMensaje(context, '¡Listo! Tu servicio quedó confirmado.');
      }
    } catch (e) {
      if (mounted) {
        mostrarMensaje(context, mensajeAmigable(e, 'No pudimos continuar'),
            error: true);
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _cancelar(Cotizacion c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Seguro que quieres cancelarla?'),
        content: Text(
            'El folio ${c.folio} quedará cancelado. Puedes pedir una nueva cotización cuando quieras.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('No, conservarla')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sí, cancelar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _ocupado = true);
    try {
      await FirebaseService.instance.cancelar(c.id);
    } catch (e) {
      if (mounted) {
        mostrarMensaje(context, mensajeAmigable(e, 'No pudimos cancelarla'),
            error: true);
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Cotizacion?>(
      stream: _stream,
      builder: (context, snap) {
        final c = snap.data;
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Cotización')),
            body: Center(child: Text('Error: ${snap.error}')),
          );
        }
        if (c == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Cotización')),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        final puedeSeguir =
            c.status == Estatus.generada || c.status == Estatus.aceptada;
        final puedeCancelar = puedeSeguir || c.status == Estatus.pendienteAsesor;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Cotización'),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Contenedor(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LineaEstado(c: c),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Folio',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: IfixColors.onSurfaceVariant)),
                                  SelectableText(
                                    c.folio,
                                    style: const TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                            EstadoChip(c.status),
                          ]),
                          const SizedBox(height: 4),
                          Text('Emitida el ${formatoFecha(c.creada)}',
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: IfixColors.onSurfaceVariant)),
                          const Divider(height: 24),
                          FilaDato('Servicio', '${c.servicioLabel} ${c.modalityLabel}'),
                          FilaDato('Equipo', c.equipmentName),
                          FilaDato('Marca / modelo', '${c.brand} ${c.model}'),
                          FilaDato('Hospital', c.hospitalName),
                          FilaDato('Ubicación', c.city),
                          if (!c.esPreventivo) ...[
                          const SizedBox(height: 8),
                          const Text('Problema reportado',
                              style: TextStyle(
                                  color: IfixColors.onSurfaceVariant)),
                          const SizedBox(height: 2),
                          Text(c.problemDescription),
                          if (c.photoUrls.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Wrap(spacing: 8, runSpacing: 8, children: [
                              for (final f in c.photoUrls)
                                FotoDataUrl(f, size: 72),
                            ]),
                          ],
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: c.esManual
                          ? Text(c.status == Estatus.cancelada
                              ? 'Se canceló antes de tener precio.'
                              : 'Un asesor revisará tu solicitud y te enviará el costo.')
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const TituloSeccion('Desglose'),
                                FilaDato(c.diagnosticConcept,
                                    formatoMoneda(c.diagnosticPrice)),
                                FilaDato(
                                    c.travelLabel, formatoMoneda(c.travelPrice)),
                                FilaDato('Subtotal', formatoMoneda(c.subtotal)),
                                FilaDato('IVA (16 %)', formatoMoneda(c.iva)),
                                const Divider(),
                                FilaDato('Total', formatoMoneda(c.total),
                                    fuerte: true),
                                const SizedBox(height: 8),
                                if (c.notaAsesor != null) ...[
                                  Text('Nota de iFix: ${c.notaAsesor}'),
                                  const SizedBox(height: 4),
                                ],
                                if (c.elaboradoPor != null) ...[
                                  Text(
                                    'Elaborada por ${c.elaboradoPor!.split(' (').first}, asesor iFix',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: IfixColors.onSurfaceVariant),
                                  ),
                                  const SizedBox(height: 4),
                                ],
                                Text(
                                  'Vigencia: $vigenciaDias días · $condicionesPago'
                                  '${catalogoPreciosDemo ? ' · Precios de demostración' : ''}',
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: IfixColors.onSurfaceVariant),
                                ),
                              ],
                            ),
                    ),
                  ),
                  if (!c.esManual && c.status != Estatus.cancelada) ...[
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pdf(c),
                          icon: const Icon(Icons.picture_as_pdf_outlined),
                          label: const Text('Descargar PDF'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _correo == 'enviando'
                              ? null
                              : () {
                                  if (!correoConfigurado) {
                                    mostrarMensaje(context,
                                        'El envío por correo aún no está disponible.',
                                        error: true);
                                    return;
                                  }
                                  _enviarCorreo(c);
                                },
                          icon: const Icon(Icons.forward_to_inbox),
                          label: Text(_correo == 'enviando'
                              ? 'Enviando...'
                              : 'Reenviar correo'),
                        ),
                      ),
                    ]),
                  ],
                  if (c.status == Estatus.confirmada) ...[
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const TituloSeccion('Datos de ingreso'),
                            if (Contacto.deCotizacion(c)
                                case Contacto(:final nombre, :final telefonos)) ...[
                              FilaDato('Contacto', nombre.isEmpty ? '—' : nombre),
                              for (final t in telefonos) FilaDato('Teléfono', t),
                            ],
                            FilaDato('Ubicación', c.ingresoAddress ?? '—'),
                            FilaDato('Lugar de atención', c.ingresoArea ?? '—'),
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
          bottomNavigationBar: (puedeSeguir || puedeCancelar)
              ? SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (puedeSeguir)
                          FilledButton(
                            onPressed: _ocupado ? null : () => _seguir(c),
                            child: Text(c.status == Estatus.aceptada
                                ? 'Completar datos de ingreso'
                                : 'Aceptar y continuar'),
                          ),
                        if (puedeCancelar) ...[
                          const SizedBox(height: 4),
                          TextButton(
                            onPressed: _ocupado ? null : () => _cancelar(c),
                            child: const Text('Cancelar cotización'),
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              : null,
        );
      },
    );
  }
}
