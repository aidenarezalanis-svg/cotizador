import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

class PestanaBarra {
  const PestanaBarra({
    required this.icono,
    required this.iconoActivo,
    required this.nombre,
  });
  final IconData icono;
  final IconData iconoActivo;
  final String nombre;
}

const _curva = Curves.easeInOutCubic;

/// Alto de las pestañas y ancho de las inactivas (área táctil mínima).
const double _toque = 48;
const double _tamanoIcono = 22;
const double _separacion = 6;

/// Deja el ícono centrado cuando la pestaña mide [_toque].
const double _rellenoPestana = (_toque - _tamanoIcono) / 2;

const _estiloNombre = TextStyle(fontSize: 14, fontWeight: FontWeight.w600);

/// Cápsula flotante centrada abajo, del ancho de su contenido. La pestaña
/// activa crece y muestra su nombre; las demás muestran solo el ícono. La
/// barra cambia de tamaño a la par, siempre centrada.
class BarraPestanas extends StatelessWidget {
  const BarraPestanas({
    super.key,
    required this.pestanas,
    required this.activa,
    required this.onCambiar,
  });
  final List<PestanaBarra> pestanas;
  final int activa;
  final ValueChanged<int> onCambiar;

  static const _fondo = Color(0xFFFDFDFE);
  static const _borde = Color(0xFFE6EAF5);
  static const _duracion = Duration(milliseconds: 350);
  static const double _margen = 16;
  static const double _relleno = 8;
  static const double _grosorBorde = 1;
  static const double _entrePestanas = 8;
  static const double _anchoMinimo = 200;

  /// Lo que la barra ocupa además de sus pestañas, a lo ancho.
  double get _anchoFijo =>
      (_relleno + _grosorBorde) * 2 + _entrePestanas * (pestanas.length - 1);

  /// Lo que crece una pestaña al activarse: espacio + nombre, sin quitarles a
  /// las demás su ancho mínimo. Si no cabe, el nombre se recorta.
  double _anchoNombre(BuildContext context, String nombre, double disponible) {
    final pintor = TextPainter(
      text: TextSpan(
        text: nombre,
        style: DefaultTextStyle.of(context).style.merge(_estiloNombre),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final ideal = _separacion + pintor.width.ceilToDouble();
    pintor.dispose();
    return math.max(
        0, math.min(ideal, disponible - _toque * pestanas.length));
  }

  @override
  Widget build(BuildContext context) {
    final duracion =
        MediaQuery.disableAnimationsOf(context) ? Duration.zero : _duracion;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(_margen, 8, _margen, _margen),
        child: LayoutBuilder(
          builder: (context, medidas) => Center(
            heightFactor: 1,
            // Sin ancho propio: sigue cuadro a cuadro el de las pestañas.
            child: Container(
              constraints: const BoxConstraints(minWidth: _anchoMinimo),
              padding: const EdgeInsets.all(_relleno),
              decoration: BoxDecoration(
                color: _fondo,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: _borde, width: _grosorBorde),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1A2F387F),
                    blurRadius: 16,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < pestanas.length; i++) ...[
                      if (i > 0) const SizedBox(width: _entrePestanas),
                      _Pestana(
                        datos: pestanas[i],
                        activa: i == activa,
                        anchoNombre: _anchoNombre(context, pestanas[i].nombre,
                            medidas.maxWidth - _anchoFijo),
                        duracion: duracion,
                        onTap: () => onCambiar(i),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Pestana extends StatelessWidget {
  const _Pestana({
    required this.datos,
    required this.activa,
    required this.anchoNombre,
    required this.duracion,
    required this.onTap,
  });
  final PestanaBarra datos;
  final bool activa;
  final double anchoNombre;
  final Duration duracion;
  final VoidCallback onTap;

  static const _inactivo = Color(0xFF4A4F5E);

  @override
  Widget build(BuildContext context) {
    final toque =
        InkWell(customBorder: const StadiumBorder(), onTap: onTap);
    return Semantics(
      container: true,
      button: true,
      selected: activa,
      label: datos.nombre,
      onTap: onTap,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: duracion,
        curve: _curva,
        width: activa ? _toque + anchoNombre : _toque,
        height: _toque,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          // Mismo azul con alfa 0: desde Colors.transparent (negro) el tono
          // se ensuciaría a media animación.
          color: activa ? IfixColors.primary : IfixColors.primary.withAlpha(0),
          borderRadius: BorderRadius.circular(_toque / 2),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Misma duración y curva que el ancho: avanzan a la par.
              TweenAnimationBuilder<double>(
                tween: Tween(end: activa ? 1 : 0),
                duration: duracion,
                curve: _curva,
                builder: (_, avance, __) => _contenido(avance),
              ),
              // Capa táctil aparte: quitar el Tooltip no reinicia la animación.
              if (activa)
                toque
              else
                Tooltip(message: datos.nombre, child: toque),
            ],
          ),
        ),
      ),
    );
  }

  /// Ícono y nombre con [avance] de 0 (inactiva) a 1 (activa).
  Widget _contenido(double avance) {
    final color = Color.lerp(_inactivo, Colors.white, avance);
    return OverflowBox(
      alignment: Alignment.centerLeft,
      minWidth: 0,
      maxWidth: double.infinity,
      child: Padding(
        padding: const EdgeInsets.only(left: _rellenoPestana),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              avance > 0.5 ? datos.iconoActivo : datos.icono,
              size: _tamanoIcono,
              color: color,
            ),
            if (avance > 0)
              ClipRect(
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: avance,
                  child: Opacity(
                    opacity: avance,
                    child: Transform.translate(
                      offset: Offset(-8 * (1 - avance), 0),
                      child: Container(
                        width: anchoNombre,
                        padding: const EdgeInsets.only(left: _separacion),
                        child: Text(
                          datos.nombre,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: _estiloNombre.copyWith(color: color),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
