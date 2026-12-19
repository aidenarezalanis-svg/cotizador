import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/modelos.dart';
import '../services/firebase_service.dart';
import '../theme.dart';

final NumberFormat _mxn =
    NumberFormat.currency(locale: 'es_MX', symbol: r'$', decimalDigits: 2);

String formatoMoneda(double v) => '${_mxn.format(v)} MXN';

const _meses = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun',
  'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
];

String formatoFecha(DateTime d) => '${d.day} ${_meses[d.month - 1]} ${d.year}';

/// Títulos al inicio del nombre: "Dra. ", "ING ", "Lic."...
final _titulos = RegExp(
  r'^(?:(?:dra?|ing|lic|mtr[oa])(?:\.\s*|\s+|$))+',
  caseSensitive: false,
);

/// "Dra. Laura Méndez" → "Hola, Laura". Sin nombre, solo "Hola".
String saludoPara(String nombreCompleto) {
  final nombre = nombreCompleto.trim().replaceFirst(_titulos, '');
  if (nombre.isEmpty) return 'Hola';
  return 'Hola, ${nombre.split(RegExp(r'\s+')).first}';
}

/// Texto bajo el saludo: hospital (si hay) y la pregunta.
String preguntaInicio(String hospital) {
  const pregunta = '¿Qué necesitas cotizar hoy?';
  final h = hospital.trim();
  return h.isEmpty ? pregunta : '$h · $pregunta';
}

/// Mensaje breve abajo de la pantalla. Los avisos de "error" usan un tono
/// suave (no rojo) y un ícono, para no asustar al usuario.
void mostrarMensaje(BuildContext context, String texto, {bool error = false}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: error ? IfixColors.warning : IfixColors.onSurface,
      duration: Duration(seconds: error ? 5 : 3),
      content: Row(children: [
        Icon(
          error ? Icons.info_outline : Icons.check_circle_outline,
          color: error ? IfixColors.onWarning : Colors.white,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            texto,
            style: TextStyle(
                color: error ? IfixColors.onWarning : Colors.white),
          ),
        ),
      ]),
    ),
  );
}

/// Traduce un error técnico a algo que una persona entiende y puede resolver.
String mensajeAmigable(Object error, String queIntentabamos) {
  final t = '$error'.toLowerCase();
  final String ayuda;
  if (t.contains('network') ||
      t.contains('unavailable') ||
      t.contains('socket') ||
      t.contains('timeout') ||
      t.contains('failed host lookup')) {
    ayuda = 'Parece que no hay internet. Revisa tu conexión e inténtalo de nuevo.';
  } else if (t.contains('permission-denied') || t.contains('permission_denied')) {
    ayuda = 'Tu sesión no tiene permiso para esto. Cierra sesión, vuelve a entrar e inténtalo otra vez.';
  } else {
    ayuda = 'Inténtalo de nuevo en un momento. Si sigue pasando, escríbenos.';
  }
  return '$queIntentabamos. $ayuda';
}

/// Ancho máximo para que en web/tablet se vea como app móvil.
class Contenedor extends StatelessWidget {
  const Contenedor({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: child,
        ),
      );
}

class EstadoChip extends StatelessWidget {
  const EstadoChip(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final (texto, fondo, color, icono) = switch (status) {
      Estatus.generada => (
          'Cotizada',
          IfixColors.surfaceVariant,
          IfixColors.primary,
          Icons.description_outlined
        ),
      Estatus.pendienteAsesor => (
          'En revisión',
          IfixColors.warning,
          IfixColors.onWarning,
          Icons.support_agent
        ),
      Estatus.aceptada => (
          'Aceptada',
          IfixColors.secondaryContainer,
          IfixColors.secondary,
          Icons.thumb_up_outlined
        ),
      Estatus.confirmada => (
          'Confirmada',
          IfixColors.success,
          IfixColors.onSuccess,
          Icons.verified_outlined
        ),
      _ => (
          'Cancelada',
          IfixColors.surfaceContainer,
          IfixColors.onSurfaceVariant,
          Icons.cancel_outlined
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            texto,
            style: TextStyle(
                color: color, fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// Muestra una foto guardada como data URL.
/// Con [ampliable], un toque la abre en grande (con zoom de pellizco).
class FotoDataUrl extends StatelessWidget {
  const FotoDataUrl(this.url,
      {super.key, this.size = 88, this.ampliable = false});
  final String url;
  final double size;
  final bool ampliable;

  @override
  Widget build(BuildContext context) {
    final bytes = FirebaseService.desdeDataUrl(url);
    final miniatura = ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: size,
        height: size,
        child: bytes == null
            ? Container(
                color: IfixColors.surfaceContainer,
                child: const Icon(Icons.image_outlined,
                    color: IfixColors.onSurfaceVariant),
              )
            : Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true),
      ),
    );
    if (!ampliable || bytes == null) return miniatura;
    return Semantics(
      button: true,
      label: 'Ver foto en grande',
      child: GestureDetector(
        onTap: () => showDialog<void>(
          context: context,
          barrierColor: Colors.black,
          builder: (_) => FotoEnGrande(bytes),
        ),
        child: miniatura,
      ),
    );
  }
}

/// Foto a pantalla completa: pellizca para hacer zoom; toca la foto
/// o la X para cerrar.
class FotoEnGrande extends StatelessWidget {
  const FotoEnGrande(this.bytes, {super.key});
  final Uint8List bytes;

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: InteractiveViewer(
                  maxScale: 5,
                  child: Center(
                    child: Image.memory(bytes, fit: BoxFit.contain),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  tooltip: 'Cerrar',
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ],
        ),
      );
}

class TituloSeccion extends StatelessWidget {
  const TituloSeccion(this.texto, {super.key});
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(
          texto,
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      );
}

class FilaDato extends StatelessWidget {
  const FilaDato(this.etiqueta, this.valor,
      {super.key, this.fuerte = false});
  final String etiqueta;
  final String valor;
  final bool fuerte;

  @override
  Widget build(BuildContext context) {
    final estilo = TextStyle(
      fontWeight: fuerte ? FontWeight.w700 : FontWeight.w400,
      fontSize: fuerte ? 16 : 14,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              etiqueta,
              style: estilo.copyWith(
                color: fuerte ? null : IfixColors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(valor, style: estilo, textAlign: TextAlign.right),
            ),
          ),
        ],
      ),
    );
  }
}

class Aviso extends StatelessWidget {
  const Aviso({
    super.key,
    required this.icono,
    required this.titulo,
    this.texto,
    this.fondo = IfixColors.success,
    this.color = IfixColors.onSuccess,
  });
  final IconData icono;
  final String titulo;
  final String? texto;
  final Color fondo;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: fondo,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icono, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo,
                      style: TextStyle(
                          color: color, fontWeight: FontWeight.w700)),
                  if (texto != null) ...[
                    const SizedBox(height: 2),
                    Text(texto!, style: TextStyle(color: color)),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
}

/// Tarjeta de un folio en las listas.
class TarjetaFolio extends StatelessWidget {
  const TarjetaFolio({
    super.key,
    required this.c,
    required this.onTap,
    this.subtitulo,
  });
  final Cotizacion c;
  final VoidCallback onTap;

  /// Línea extra (en el Panel iFix: hospital y ciudad).
  final String? subtitulo;

  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.folio,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${c.servicioCorto} · ${c.modalityLabel} · ${c.brand}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (subtitulo != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitulo!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ],
                      const SizedBox(height: 2),
                      Text(
                        formatoFecha(c.creada),
                        style: const TextStyle(
                            color: IfixColors.onSurfaceVariant, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    EstadoChip(c.status),
                    const SizedBox(height: 6),
                    Text(
                      c.esManual ? 'Por cotizar' : formatoMoneda(c.total),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
}

class PantallaCarga extends StatelessWidget {
  const PantallaCarga({super.key, required this.texto});
  final String texto;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const LogoIfix(),
              const SizedBox(height: 16),
              const CircularProgressIndicator(),
              const SizedBox(height: 12),
              Text(texto),
            ],
          ),
        ),
      );
}

/// Logo horizontal oficial de I Fix Medical Solutions.
/// [size] es la altura; el ancho sigue la proporción del logo (≈ 4.5:1).
class LogoIfix extends StatelessWidget {
  const LogoIfix({super.key, this.size = 44});
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/logo/ifix_horizontal.png',
        height: size,
        fit: BoxFit.contain,
        semanticLabel: 'I Fix Medical Solutions',
      );
}

/// Línea de estado de una cotización: Solicitud → Cotización → Aceptada → Ingreso.
/// Le dice al cliente en qué paso va y qué sigue.
class LineaEstado extends StatelessWidget {
  const LineaEstado({super.key, required this.c});
  final Cotizacion c;

  static const _pasos = ['Solicitud', 'Cotización', 'Aceptada', 'Ingreso'];

  /// Pasos ya completados (0 a 4).
  int get _completados => switch (c.status) {
        Estatus.pendienteAsesor => 1,
        Estatus.generada => 2,
        Estatus.aceptada => 3,
        Estatus.confirmada => 4,
        _ => 0,
      };

  String get _queSigue => switch (c.status) {
        Estatus.pendienteAsesor =>
          'Un asesor de iFix está preparando tu precio. Te avisamos por correo en cuanto esté listo.',
        Estatus.generada =>
          'Tu cotización está lista. Revísala y dinos si seguimos con el servicio.',
        Estatus.aceptada =>
          'Solo faltan los datos para que nuestro ingeniero pueda entrar al hospital.',
        Estatus.confirmada =>
          '¡Todo listo! iFix te contactará para agendar la visita.',
        _ => 'Esta cotización se canceló. Puedes pedir una nueva cuando quieras.',
      };

  @override
  Widget build(BuildContext context) {
    final cancelada = c.status == Estatus.cancelada;
    final hechos = _completados;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                for (var i = 0; i < _pasos.length; i++) ...[
                  Expanded(
                    child: Column(children: [
                      _Punto(
                        hecho: !cancelada && i < hechos,
                        actual: !cancelada && i == hechos,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _pasos[i],
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: (!cancelada && i == hechos)
                              ? FontWeight.w700
                              : FontWeight.w400,
                          color: (!cancelada && i <= hechos)
                              ? IfixColors.onSurface
                              : IfixColors.outline,
                        ),
                      ),
                    ]),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cancelada
                    ? IfixColors.surfaceContainer
                    : IfixColors.surfaceVariant,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    cancelada ? Icons.cancel_outlined : Icons.lightbulb_outline,
                    size: 20,
                    color: cancelada ? IfixColors.outline : IfixColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_queSigue)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Punto extends StatelessWidget {
  const _Punto({required this.hecho, required this.actual});
  final bool hecho;
  final bool actual;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: hecho
              ? IfixColors.secondary
              : actual
                  ? IfixColors.primary
                  : Colors.white,
          border: Border.all(
            color: hecho || actual ? Colors.transparent : IfixColors.outlineVariant,
            width: 2,
          ),
        ),
        child: hecho
            ? const Icon(Icons.check, size: 16, color: Colors.white)
            : actual
                ? const Icon(Icons.more_horiz, size: 16, color: Colors.white)
                : null,
      );
}

/// Encabezado de cada paso del asistente: "Paso 2 de 4" + pregunta grande.
class EncabezadoPaso extends StatelessWidget {
  const EncabezadoPaso({
    super.key,
    required this.paso,
    required this.total,
    required this.pregunta,
    this.ayuda,
  });
  final int paso;
  final int total;
  final String pregunta;
  final String? ayuda;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Paso $paso de $total',
              style: const TextStyle(
                  color: IfixColors.primary, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(
            pregunta,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          if (ayuda != null) ...[
            const SizedBox(height: 6),
            Text(ayuda!,
                style: const TextStyle(color: IfixColors.onSurfaceVariant)),
          ],
          const SizedBox(height: 20),
        ],
      );
}

/// Pista amable cuando falta algo en un paso (en lugar de un error rojo).
class PistaAmable extends StatelessWidget {
  const PistaAmable(this.texto, {super.key});
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(children: [
          const Icon(Icons.info_outline, size: 18, color: IfixColors.onWarning),
          const SizedBox(width: 6),
          Expanded(
            child: Text(texto,
                style: const TextStyle(color: IfixColors.onWarning)),
          ),
        ]),
      );
}
