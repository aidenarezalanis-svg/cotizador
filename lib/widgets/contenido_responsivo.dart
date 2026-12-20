import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Desde qué ancho de pantalla deja de ser celular o tablet.
const double _desdeTablet = 600;
const double _desdeEscritorio = 900;

bool esCelular(BuildContext context) =>
    MediaQuery.sizeOf(context).width < _desdeTablet;

bool esEscritorio(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= _desdeEscritorio;

/// Ancho máximo del contenido, sin contar los márgenes.
abstract final class Anchos {
  static const double formulario = 720;
  static const double lista = 900;
  static const double tablero = 1100;

  /// Detalles: dos columnas en escritorio; si no, una.
  static double detalle(BuildContext context) =>
      esEscritorio(context) ? tablero : formulario;
}

double _margen(BuildContext context, {double celular = 16}) =>
    esCelular(context) ? celular : (esEscritorio(context) ? 32 : 24);

/// Centra [child] con un ancho máximo y margen lateral según la pantalla.
class ContenidoResponsivo extends StatelessWidget {
  const ContenidoResponsivo({
    super.key,
    required this.ancho,
    this.margenCelular = 16,
    required this.child,
  });
  final double ancho;
  final double margenCelular;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final margen = _margen(context, celular: margenCelular);
    return Align(
      alignment: Alignment.topCenter,
      heightFactor: 1,
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(maxWidth: ancho + margen * 2),
        padding: EdgeInsets.symmetric(horizontal: margen),
        child: child,
      ),
    );
  }
}

/// Encabezado con el fondo a todo lo ancho y lo demás alineado con el
/// contenido de la pantalla. En celular es un AppBar normal.
class EncabezadoResponsivo extends StatelessWidget
    implements PreferredSizeWidget {
  const EncabezadoResponsivo({
    super.key,
    required this.ancho,
    required this.title,
    this.leading,
    this.titleSpacing,
    this.actions = const [],
    this.margenAcciones = 0,
    this.sangriaAcciones = 0,
    this.toolbarHeight = kToolbarHeight,
    this.bottom,
  });
  final double ancho;
  final Widget title;

  /// Si falta y se puede regresar, sale la flecha de siempre.
  final Widget? leading;
  final double? titleSpacing;
  final List<Widget> actions;

  /// Espacio a la derecha de las acciones en celular.
  final double margenAcciones;

  /// Aire propio de la última acción; se descuenta para que lo que se ve
  /// quede alineado con el contenido.
  final double sangriaAcciones;
  final double toolbarHeight;
  final PreferredSizeWidget? bottom;

  /// Aire alrededor del ícono en un botón de 48.
  static const double _sangriaFlecha = 12;

  @override
  Size get preferredSize =>
      Size.fromHeight(toolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    if (esCelular(context)) {
      return AppBar(
        leading: leading,
        titleSpacing: titleSpacing,
        toolbarHeight: toolbarHeight,
        title: title,
        actions: actions,
        actionsPadding: EdgeInsets.only(right: margenAcciones),
        bottom: bottom,
      );
    }
    final regresa = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    final flecha = leading ?? (regresa ? const BackButton() : null);
    final margen = _margen(context);
    return AppBar(
      automaticallyImplyLeading: false,
      titleSpacing: 0,
      toolbarHeight: toolbarHeight,
      bottom: bottom,
      title: Align(
        heightFactor: 1,
        child: Container(
          constraints: BoxConstraints(maxWidth: ancho + margen * 2),
          padding: EdgeInsets.only(
            left: margen - (flecha == null ? 0 : _sangriaFlecha),
            right: margen - sangriaAcciones,
          ),
          child: Row(children: [
            if (flecha != null) ...[flecha, const SizedBox(width: 4)],
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                heightFactor: 1,
                child: title,
              ),
            ),
            ...actions,
          ]),
        ),
      ),
    );
  }
}

/// Botones fijos de abajo, del mismo ancho que el contenido.
class BarraAcciones extends StatelessWidget {
  const BarraAcciones({
    super.key,
    required this.ancho,
    this.margenCelular = 16,
    this.arriba = 16,
    required this.child,
  });
  final double ancho;
  final double margenCelular;
  final double arriba;
  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(top: arriba, bottom: 16),
          child: ContenidoResponsivo(
            ancho: ancho,
            margenCelular: margenCelular,
            child: child,
          ),
        ),
      );
}

/// Cuadrícula con tarjetas de alto fijo, que crece si la letra es muy grande.
/// [texto] es lo que ocupa el texto de la tarjeta y [fijo], lo demás.
SliverGridDelegate cuadriculaFija(
  BuildContext context, {
  required int columnas,
  required double alto,
  required double fijo,
  required double texto,
}) =>
    SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columnas,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      mainAxisExtent: math.max(
          alto, fijo + MediaQuery.textScalerOf(context).scale(texto)),
    );
