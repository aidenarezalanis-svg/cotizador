import 'package:flutter/material.dart';

import '../data/catalogo.dart';
import '../data/precio.dart';
import '../models/modelos.dart';
import '../services/correo_service.dart';
import '../services/firebase_service.dart';
import '../theme.dart';
import '../widgets/comunes.dart';
import '../widgets/contenido_responsivo.dart';
import 'detalle_screen.dart';

/// Confirmación después de enviar la solicitud: le da certeza al usuario
/// de que todo salió bien, le muestra su folio y le dice qué sigue.
class ExitoScreen extends StatefulWidget {
  const ExitoScreen({
    super.key,
    required this.cotizacionId,
    required this.perfil,
    required this.automatica,
  });
  final String cotizacionId;
  final Perfil perfil;
  final bool automatica;

  @override
  State<ExitoScreen> createState() => _ExitoScreenState();
}

class _ExitoScreenState extends State<ExitoScreen> {
  Cotizacion? _c;

  /// 'enviando', 'enviado', 'sin_configurar' o 'error'.
  String _correo = 'enviando';
  bool _ofrecerHospital = false;

  @override
  void initState() {
    super.initState();
    _cargarYEnviar();
  }

  Future<void> _cargarYEnviar() async {
    try {
      final c = await FirebaseService.instance.obtenerCotizacion(widget.cotizacionId);
      if (!mounted || c == null) return;
      setState(() => _c = c);
      _revisarHospital();
      if (!correoConfigurado) {
        setState(() => _correo = 'sin_configurar');
        return;
      }
      final error = await enviarCotizacionPorCorreo(
        c,
        nombreCliente: widget.perfil.nombrePara(c),
      );
      if (mounted) setState(() => _correo = error == null ? 'enviado' : 'error');
    } catch (_) {
      if (mounted) setState(() => _correo = 'error');
    }
  }

  /// En la primera cotización de una cuenta sin hospital, ofrece guardarlo.
  Future<void> _revisarHospital() async {
    if (widget.perfil.hospitalName.isNotEmpty) return;
    try {
      final mias = await FirebaseService.instance
          .misCotizaciones(widget.perfil.uid)
          .first;
      if (mounted && mias.length <= 1) setState(() => _ofrecerHospital = true);
    } catch (e) {
      // Es solo una sugerencia; también se puede llenar en Cuenta.
      debugPrint('[exito] no se pudo revisar si es la primera: $e');
    }
  }

  Future<void> _guardarHospital(Cotizacion c) async {
    final p = widget.perfil;
    setState(() => _ofrecerHospital = false);
    try {
      await FirebaseService.instance.actualizarPerfil(
        p.uid,
        displayName: p.displayName,
        hospitalName: c.hospitalName,
        notificationEmail: p.notificationEmail,
        city: p.city.isEmpty ? c.city : p.city,
      );
      if (mounted) mostrarMensaje(context, 'Guardamos tu hospital');
    } catch (e) {
      if (!mounted) return;
      setState(() => _ofrecerHospital = true);
      mostrarMensaje(
          context, mensajeAmigable(e, 'No pudimos guardar tu hospital'),
          error: true);
    }
  }

  Widget _ofertaHospital(Cotizacion c) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            const Text('¿Guardar este hospital en tu cuenta?',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(c.hospitalName, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(() => _ofrecerHospital = false),
                  child: const Text('No'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => _guardarHospital(c),
                  child: const Text('Sí'),
                ),
              ),
            ]),
          ]),
        ),
      );

  void _verCotizacion() => Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => DetalleScreen(
            cotizacionId: widget.cotizacionId,
            perfil: widget.perfil,
          ),
        ),
      );

  Widget _estadoCorreo() {
    final correo = widget.perfil.notificationEmail;
    final (icono, texto, color) = switch (_correo) {
      'enviando' => (Icons.forward_to_inbox, 'Enviándola a $correo...', IfixColors.onSurfaceVariant),
      'enviado' => (Icons.mark_email_read_outlined, 'Te la enviamos a $correo', IfixColors.secondary),
      'sin_configurar' => (Icons.phone_iphone, 'Puedes verla aquí en la app cuando quieras', IfixColors.onSurfaceVariant),
      _ => (Icons.info_outline, 'No pudimos mandarla por correo, pero está guardada aquí en la app.', IfixColors.onWarning),
    };
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (_correo == 'enviando')
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else
          Icon(icono, size: 18, color: color),
        const SizedBox(width: 8),
        Flexible(
          child: Text(texto,
              textAlign: TextAlign.center, style: TextStyle(color: color)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final auto = widget.automatica;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: ContenidoResponsivo(
              ancho: Anchos.formulario,
              margenCelular: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Check animado
                  Center(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 600),
                      curve: Curves.elasticOut,
                      builder: (_, v, child) =>
                          Transform.scale(scale: v, child: child),
                      child: Container(
                        width: 96,
                        height: 96,
                        decoration: const BoxDecoration(
                          color: IfixColors.secondaryContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          auto ? Icons.check_rounded : Icons.support_agent,
                          size: 56,
                          color: IfixColors.secondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    auto ? '¡Tu cotización está lista!' : '¡Recibimos tu solicitud!',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    auto
                        ? 'La calculamos con los precios actuales de nuestro catálogo. Es válida por $vigenciaDias días.'
                        : 'Un asesor de iFix la revisará y te enviará el precio por correo.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: IfixColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: c == null
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(8),
                                child: CircularProgressIndicator(),
                              ),
                            )
                          : Column(children: [
                              const Text('Tu folio',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: IfixColors.onSurfaceVariant)),
                              SelectableText(
                                c.folio,
                                style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700),
                              ),
                              if (auto) ...[
                                const Divider(height: 24),
                                FilaDato('Total', formatoPrecio(c.total),
                                    fuerte: true),
                              ],
                            ]),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _estadoCorreo(),
                  if (_ofrecerHospital && c != null) ...[
                    const SizedBox(height: 24),
                    _ofertaHospital(c),
                  ],
                  const SizedBox(height: 32),
                  FilledButton(
                    onPressed: _verCotizacion,
                    child: Text(auto ? 'Ver mi cotización' : 'Ver mi solicitud'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Volver al inicio'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
