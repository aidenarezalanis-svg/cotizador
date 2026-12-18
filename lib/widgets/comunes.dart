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

void mostrarMensaje(BuildContext context, String texto, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(texto),
      backgroundColor: error ? IfixColors.error : null,
      behavior: SnackBarBehavior.floating,
    ),
  );
}

/// Ancho máximo para que en web/tablet se vea como app móvil.
class Contenedor extends StatelessWidget {
  const Contenedor({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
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
class FotoDataUrl extends StatelessWidget {
  const FotoDataUrl(this.url, {super.key, this.size = 88});
  final String url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bytes = FirebaseService.desdeDataUrl(url);
    return ClipRRect(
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
  }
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

class LogoIfix extends StatelessWidget {
  const LogoIfix({super.key, this.size = 44});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: IfixColors.primary,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(Icons.biotech, color: Colors.white, size: size * 0.55),
      );
}
