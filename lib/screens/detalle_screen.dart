import 'package:flutter/material.dart';

import '../data/catalogo.dart';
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
  bool _correoIntentado = false;

  Future<void> _enviarCorreo(Cotizacion c) async {
    _correoIntentado = true;
    setState(() => _correo = 'enviando');
    final error =
        await enviarCotizacionPorCorreo(c, nombreCliente: widget.perfil.displayName);
    if (!mounted) return;
    setState(() => _correo = error ?? 'enviado');
    if (error != null) mostrarMensaje(context, error, error: true);
  }

  Future<void> _pdf(Cotizacion c) async {
    try {
      await compartirPdfCotizacion(c, nombreCliente: widget.perfil.displayName);
    } catch (e) {
      if (mounted) mostrarMensaje(context, 'No se pudo generar el PDF: $e', error: true);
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
      if (mounted) mostrarMensaje(context, 'No se pudo continuar: $e', error: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _cancelar(Cotizacion c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Cancelar cotización?'),
        content: Text('El folio ${c.folio} quedará cancelado.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Volver')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: IfixColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancelar cotización'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _ocupado = true);
    try {
      await FirebaseService.instance.cancelar(c.id);
    } catch (e) {
      if (mounted) mostrarMensaje(context, 'No se pudo cancelar: $e', error: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Widget _aviso(Cotizacion c) {
    switch (c.status) {
      case Estatus.cancelada:
        return const Aviso(
          icono: Icons.cancel_outlined,
          titulo: 'Cotización cancelada',
          fondo: IfixColors.surfaceContainer,
          color: IfixColors.onSurface,
        );
      case Estatus.confirmada:
        return const Aviso(
          icono: Icons.verified_outlined,
          titulo: 'Servicio e ingreso confirmados',
          texto: 'iFix te contactará para agendar la visita.',
        );
      case Estatus.pendienteAsesor:
        return Aviso(
          icono: Icons.support_agent,
          titulo: 'Solicitud turnada a un asesor iFix',
          texto: 'Te enviaremos la cotización a ${c.notificationEmail}.',
          fondo: IfixColors.warning,
          color: IfixColors.onWarning,
        );
      default:
        if (_correo == 'enviando') {
          return Aviso(
            icono: Icons.forward_to_inbox,
            titulo: 'Tu cotización está lista',
            texto: 'Enviándola a ${c.notificationEmail}...',
          );
        }
        if (_correo == 'enviado') {
          return Aviso(
            icono: Icons.mark_email_read_outlined,
            titulo: 'Cotización enviada a tu correo',
            texto: c.notificationEmail,
          );
        }
        if (_correo != null) {
          return Aviso(
            icono: Icons.mail_lock_outlined,
            titulo: 'Cotización generada; no se pudo enviar el correo',
            texto: 'Puedes reenviarla con el botón de correo de arriba.',
            fondo: IfixColors.warning,
            color: IfixColors.onWarning,
          );
        }
        return Aviso(
          icono: Icons.request_quote_outlined,
          titulo: widget.recienCreada
              ? 'Tu cotización está lista'
              : 'Cotización generada',
          texto: 'Correo de notificación: ${c.notificationEmail}',
        );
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
        if (widget.recienCreada && !_correoIntentado && correoConfigurado) {
          _correoIntentado = true;
          WidgetsBinding.instance
              .addPostFrameCallback((_) => _enviarCorreo(c));
        }
        final puedeSeguir =
            c.status == Estatus.generada || c.status == Estatus.aceptada;
        final puedeCancelar = puedeSeguir || c.status == Estatus.pendienteAsesor;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Cotización'),
            actions: [
              if (!c.esManual && c.status != Estatus.cancelada)
                IconButton(
                  tooltip: 'Descargar PDF',
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  onPressed: () => _pdf(c),
                ),
              if (c.status != Estatus.cancelada)
                IconButton(
                  tooltip: 'Enviar por correo',
                  icon: const Icon(Icons.forward_to_inbox),
                  onPressed: _correo == 'enviando'
                      ? null
                      : () {
                          if (!correoConfigurado) {
                            mostrarMensaje(context,
                                'Configura EmailJS en lib/services/correo_service.dart',
                                error: true);
                            return;
                          }
                          _enviarCorreo(c);
                        },
                ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Contenedor(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _aviso(c),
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
                          ? const Text(
                              'Un asesor revisará tu solicitud y te enviará el costo.')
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
                            child: const Text('Seguir con el servicio'),
                          ),
                        if (puedeCancelar) ...[
                          const SizedBox(height: 8),
                          OutlinedButton(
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
