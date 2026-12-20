import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
// Está en dev_dependencies: no trae código nativo para Android, y las
// compilaciones web sí incluyen esos plugins.
// ignore: depend_on_referenced_packages
import 'package:flutter_native_splash/flutter_native_splash.dart';

import 'widgets/comunes.dart';

/// Nada del arranque espera más que esto.
const limiteArranque = Duration(seconds: 10);

/// Deja rastro en la consola de en qué paso va el inicio.
void pasoArranque(String paso) => debugPrint('[arranque] $paso');

/// Splash nativo: se queda hasta saber qué pantalla sigue.
class Splash {
  static Timer? _tope;

  static void conservar(WidgetsBinding binding) {
    FlutterNativeSplash.preserve(widgetsBinding: binding);
    _tope = Timer(limiteArranque, quitar);
  }

  /// Llamarlo más de una vez no hace nada.
  static void quitar() {
    if (_tope == null) return;
    _tope!.cancel();
    _tope = null;
    pasoArranque('se quita el splash');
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

/// Primero Firebase, después la sesión, y según ella la app o el login. Si
/// algo falla o tarda demasiado muestra el login con un aviso; si la sesión
/// responde después, entra sola.
class Arranque extends StatefulWidget {
  const Arranque({
    super.key,
    required this.iniciar,
    this.antesDeSesion,
    required this.sesion,
    required this.login,
    required this.dentro,
  });

  /// Firebase.initializeApp.
  final Future<void> Function() iniciar;

  /// Con Firebase listo y antes de consultar la sesión: aquí se cierra la que
  /// no se quiso mantener. Cuenta dentro del mismo límite de tiempo.
  final Future<void> Function()? antesDeSesion;

  /// Solo se llama cuando lo anterior ya terminó.
  final Stream<User?> Function() sesion;

  /// [aviso] si el arranque falló; [conectar] lo vuelve a intentar.
  final Widget Function(String? aviso, Future<void> Function() conectar) login;
  final Widget Function(User usuario) dentro;

  @override
  State<Arranque> createState() => _ArranqueState();
}

class _ArranqueState extends State<Arranque> {
  final _primeraRespuesta = Completer<void>();
  Future<void>? _preparacion;
  StreamSubscription<User?>? _sub;
  User? _usuario;
  bool _listo = false;
  String? _aviso;

  @override
  void initState() {
    super.initState();
    _arrancar();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _arrancar() async {
    try {
      await _iniciarYEscuchar().timeout(limiteArranque);
    } catch (e) {
      _fallo(e);
    }
  }

  Future<void> _iniciarYEscuchar() async {
    await _conectar();
    await _primeraRespuesta.future;
  }

  /// Sin Firebase listo no se toca la sesión.
  Future<void> _conectar() async {
    pasoArranque('Firebase.initializeApp: inicia');
    await widget.iniciar();
    pasoArranque('Firebase.initializeApp: listo');
    if (!mounted || _sub != null) return;
    await _prepararSesion();
    if (!mounted || _sub != null) return;
    pasoArranque('sesión: esperando respuesta');
    _sub = widget.sesion().listen(_alCambiarSesion, onError: _fallo);
  }

  /// Corre una sola vez aunque se reintente: repetirlo tarde podría cerrar una
  /// sesión recién iniciada. Solo se repite si falló.
  Future<void> _prepararSesion() async {
    final antes = widget.antesDeSesion;
    if (antes == null) return;
    pasoArranque('mantener sesión: revisando');
    try {
      await (_preparacion ??= antes());
      pasoArranque('mantener sesión: listo');
    } catch (_) {
      _preparacion = null;
      rethrow;
    }
  }

  void _alCambiarSesion(User? usuario) {
    pasoArranque('sesión: ${usuario == null ? 'no hay' : 'iniciada'}');
    if (!_primeraRespuesta.isCompleted) _primeraRespuesta.complete();
    if (!mounted) return;
    setState(() {
      _usuario = usuario;
      _listo = true;
      _aviso = null;
    });
  }

  void _fallo(Object e) {
    pasoArranque('falló: $e');
    if (!mounted || _listo) return;
    setState(() {
      _listo = true;
      _aviso = mensajeAmigable(e, 'No pudimos revisar tu sesión');
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_listo) {
      return const PantallaCarga(texto: 'Iniciando iFix Cotizador...');
    }
    final usuario = _usuario;
    // Con sesión, el splash se quita cuando ya se sabe si la cuenta es admin.
    if (usuario != null) return widget.dentro(usuario);
    return QuitarSplash(
      child: widget.login(
          _aviso, () => _conectar().timeout(limiteArranque)),
    );
  }
}
