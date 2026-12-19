import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Fila deslizable que se desvanece hacia [fondo] en el borde donde queda
/// contenido por ver.
class FilaDesvanecida extends StatefulWidget {
  const FilaDesvanecida({
    super.key,
    required this.fondo,
    required this.children,
    this.separacion = 8,
  });
  final Color fondo;
  final List<Widget> children;
  final double separacion;

  static const double anchoDesvanecido = 32;

  @override
  State<FilaDesvanecida> createState() => FilaDesvanecidaState();
}

class FilaDesvanecidaState extends State<FilaDesvanecida> {
  static const _transicion = Duration(milliseconds: 200);
  static const _desplazamiento = Duration(milliseconds: 300);

  final _scroll = ScrollController();
  late final List<GlobalKey> _claves = [
    for (final _ in widget.children) GlobalKey(),
  ];
  bool _masIzquierda = false;
  bool _masDerecha = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() => _revisar(_scroll.position));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _revisar(ScrollMetrics m) {
    // 1 px de tolerancia por el redondeo.
    final izquierda = m.extentBefore > 1;
    final derecha = m.extentAfter > 1;
    if (izquierda == _masIzquierda && derecha == _masDerecha) return;
    setState(() {
      _masIzquierda = izquierda;
      _masDerecha = derecha;
    });
  }

  /// Desliza lo justo para que el elemento [i] se vea completo, sin quedar
  /// bajo el desvanecido. Equivale a Scrollable.ensureVisible, que no deja
  /// margen y además movería la lista vertical que contiene a la fila.
  void mostrar(int i) {
    final objeto = _claves[i].currentContext?.findRenderObject();
    if (objeto == null || !_scroll.hasClients) return;
    const margen = FilaDesvanecida.anchoDesvanecido;
    final vista = RenderAbstractViewport.of(objeto);
    final maximo = vista.getOffsetToReveal(objeto, 0).offset - margen;
    final minimo = vista.getOffsetToReveal(objeto, 1).offset + margen;
    final p = _scroll.position;
    var destino = p.pixels;
    if (destino < minimo) destino = minimo;
    if (destino > maximo) destino = maximo;
    destino = destino.clamp(p.minScrollExtent, p.maxScrollExtent);
    if (destino == p.pixels) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(destino);
    } else {
      _scroll.animateTo(destino,
          duration: _desplazamiento, curve: Curves.easeInOutCubic);
    }
  }

  /// Anima de 0 a 1 la intensidad de un borde.
  Widget _animar(bool visible, Widget Function(double) construir) =>
      TweenAnimationBuilder<double>(
        tween: Tween(end: visible ? 1 : 0),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : _transicion,
        builder: (_, v, __) => construir(v),
      );

  Shader _degradado(Rect r, double izquierda, double derecha) {
    final borde =
        (FilaDesvanecida.anchoDesvanecido / r.width).clamp(0.0, 0.5);
    final transparente = widget.fondo.withValues(alpha: 0);
    return LinearGradient(
      colors: [
        widget.fondo.withValues(alpha: izquierda),
        transparente,
        transparente,
        widget.fondo.withValues(alpha: derecha),
      ],
      stops: [0, borde, 1 - borde, 1],
    ).createShader(Offset.zero & r.size);
  }

  @override
  Widget build(BuildContext context) {
    final fila = NotificationListener<ScrollMetricsNotification>(
      // También cambia si los textos crecen o gira la pantalla.
      onNotification: (n) {
        _revisar(n.metrics);
        return false;
      },
      child: SingleChildScrollView(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (i, hijo) in widget.children.indexed) ...[
            if (i > 0) SizedBox(width: widget.separacion),
            KeyedSubtree(key: _claves[i], child: hijo),
          ],
        ]),
      ),
    );
    return _animar(
      _masIzquierda,
      (izquierda) => _animar(
        _masDerecha,
        (derecha) => ShaderMask(
          // Pinta el color de fondo solo encima de los elementos.
          blendMode: BlendMode.srcATop,
          shaderCallback: (r) => _degradado(r, izquierda, derecha),
          child: fila,
        ),
      ),
    );
  }
}
