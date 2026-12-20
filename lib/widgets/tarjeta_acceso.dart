import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

/// Pantalla de acceso: tarjeta blanca centrada sobre una cuadrícula muy sutil,
/// con [pie] debajo.
class FondoAcceso extends StatelessWidget {
  const FondoAcceso({super.key, required this.child, required this.pie});
  final Widget child;
  final String pie;

  static const _margen = 16.0;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints.expand(),
        color: const Color(0xFFF6F7FB),
        child: CustomPaint(
          painter: const _Cuadricula(),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (_, medidas) => SingleChildScrollView(
                padding: const EdgeInsets.all(_margen),
                child: ConstrainedBox(
                  // Centra la tarjeta cuando sobra alto.
                  constraints: BoxConstraints(
                      minHeight: max(0, medidas.maxHeight - _margen * 2)),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _Tarjeta(child: child),
                      const SizedBox(height: 20),
                      Text(
                        pie,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 14, color: IfixColors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({required this.child});
  final Widget child;

  static const _anchoMaximo = 440.0;
  static final _esquinas = BorderRadius.circular(8);

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: _anchoMaximo),
        decoration: BoxDecoration(
          borderRadius: _esquinas,
          boxShadow: [
            BoxShadow(
              color: IfixColors.primary.withValues(alpha: 0.10),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Material(
          color: Colors.white,
          borderRadius: _esquinas,
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(
                height: 3,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                        colors: [IfixColors.primary, IfixColors.cian]),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(
                    MediaQuery.sizeOf(context).width < 480 ? 20 : 32),
                // En computadora Flutter encoge los controles; aquí miden igual
                // que en el celular (campos de 56).
                child: Theme(
                  data: Theme.of(context).copyWith(
                    visualDensity: VisualDensity.standard,
                    // Sin margen lateral, para alinearse con los campos.
                    checkboxTheme: const CheckboxThemeData(
                        visualDensity: VisualDensity(horizontal: -4)),
                  ),
                  child: child,
                ),
              ),
            ],
          ),
        ),
      );
}

class _Cuadricula extends CustomPainter {
  const _Cuadricula();
  static const _paso = 32.0;

  @override
  void paint(Canvas canvas, Size size) {
    final linea = Paint()
      ..color = IfixColors.primary.withValues(alpha: 0.04)
      ..strokeWidth = 1;
    for (var x = _paso; x < size.width; x += _paso) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linea);
    }
    for (var y = _paso; y < size.height; y += _paso) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linea);
    }
  }

  @override
  bool shouldRepaint(_Cuadricula anterior) => false;
}

/// Campo con su etiqueta encima, en mayúsculas pequeñas. Los lectores de
/// pantalla la anuncian como nombre del campo.
class CampoEtiquetado extends StatelessWidget {
  const CampoEtiquetado({
    super.key,
    required this.etiqueta,
    required this.child,
  });
  final String etiqueta;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Text(
              etiqueta.toUpperCase(),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: IfixColors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Semantics(label: etiqueta, child: child),
        ],
      );
}
