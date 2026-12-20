import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'contenido_responsivo.dart';

/// Página de escritorio con dos columnas. Todo se desliza junto, pero
/// [derecha] se queda a la vista.
class DosColumnas extends StatefulWidget {
  const DosColumnas({
    super.key,
    required this.izquierda,
    required this.derecha,
  });
  final Widget izquierda;
  final Widget derecha;

  @override
  State<DosColumnas> createState() => _DosColumnasState();
}

class _DosColumnasState extends State<DosColumnas> {
  static const double _anchoDerecha = 380;
  static const double _margenVertical = 24;

  final _scroll = ScrollController();
  final _claveDerecha = GlobalKey();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Cuánto baja la derecha para acompañar al scroll. Si no cabe en la
  /// pantalla, primero se recorre completa.
  double _bajada() {
    final caja = _claveDerecha.currentContext?.findRenderObject();
    if (!_scroll.hasClients || caja is! RenderBox || !caja.hasSize) return 0;
    final posicion = _scroll.position;
    if (!posicion.hasContentDimensions) return 0;
    final visible = posicion.viewportDimension - _margenVertical * 2;
    final sobra = math.max(0.0, caja.size.height - visible);
    final avance = posicion.pixels.clamp(0.0, posicion.maxScrollExtent);
    return math.max(0.0, avance - sobra);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.symmetric(vertical: _margenVertical),
        child: ContenidoResponsivo(
          ancho: Anchos.tablero,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Align(
                      alignment: Alignment.topCenter, child: widget.izquierda),
                ),
                const SizedBox(width: 24),
                SizedBox(
                  width: _anchoDerecha,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: AnimatedBuilder(
                      animation: _scroll,
                      builder: (_, child) => Transform.translate(
                          offset: Offset(0, _bajada()), child: child),
                      child: KeyedSubtree(
                          key: _claveDerecha, child: widget.derecha),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
