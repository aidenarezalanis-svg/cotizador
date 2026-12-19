import 'dart:async';

import 'package:flutter/material.dart';
// Está en dev_dependencies: no trae código nativo para Android, y las
// compilaciones web sí incluyen esos plugins.
// ignore: depend_on_referenced_packages
import 'package:flutter_native_splash/flutter_native_splash.dart';

import 'widgets/comunes.dart';

/// Splash nativo: se queda hasta saber qué pantalla sigue.
class Splash {
  /// Pase lo que pase, el splash no dura más que esto.
  static const limite = Duration(seconds: 10);

  static Timer? _tope;

  static void conservar(WidgetsBinding binding) {
    FlutterNativeSplash.preserve(widgetsBinding: binding);
    _tope = Timer(limite, quitar);
  }

  /// Llamarlo más de una vez no hace nada.
  static void quitar() {
    if (_tope == null) return;
    _tope!.cancel();
    _tope = null;
    FlutterNativeSplash.remove();
  }
}

/// Quita el splash en el mismo cuadro en que aparece [child].
class QuitarSplash extends StatefulWidget {
  const QuitarSplash({super.key, required this.child});
  final Widget child;

  @override
  State<QuitarSplash> createState() => _QuitarSplashState();
}

class _QuitarSplashState extends State<QuitarSplash> {
  @override
  void initState() {
    super.initState();
    Splash.quitar();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Espera a [iniciar] (Firebase) y muestra [child]. Si falla o tarda
/// demasiado, muestra el error con la opción de reintentar.
class Arranque extends StatefulWidget {
  const Arranque({super.key, required this.iniciar, required this.child});
  final Future<void> Function() iniciar;
  final Widget child;

  @override
  State<Arranque> createState() => _ArranqueState();
}

class _ArranqueState extends State<Arranque> {
  late Future<void> _inicio = _iniciar();

  Future<void> _iniciar() async => widget.iniciar().timeout(Splash.limite);

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
        future: _inicio,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const PantallaCarga(texto: 'Iniciando iFix Cotizador...');
          }
          if (snap.hasError) {
            return QuitarSplash(
              child: PantallaError(
                error: snap.error!,
                queIntentabamos: 'No pudimos iniciar la app',
                onReintentar: () => setState(() {
                  _inicio = _iniciar();
                }),
              ),
            );
          }
          return widget.child;
        },
      );
}
