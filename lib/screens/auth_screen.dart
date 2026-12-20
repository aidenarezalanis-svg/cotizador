import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../arranque.dart' show limiteArranque;
import '../data/validacion_contrasena.dart';
import '../data/validacion_correo.dart';
import '../services/firebase_service.dart';
import '../services/mantener_sesion.dart';
import '../theme.dart';
import '../widgets/campo_correo.dart';
import '../widgets/comunes.dart';
import '../widgets/tarjeta_acceso.dart';

/// Código de Firebase Auth → mensaje que cualquiera entiende.
String mensajeErrorAuth(String codigo) => switch (codigo) {
      'email-already-in-use' => 'Ya existe una cuenta con este correo',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' =>
        'Correo o contraseña incorrectos',
      'too-many-requests' =>
        'Hiciste muchos intentos; espera un momento y vuelve a probar',
      'network-request-failed' => 'Revisa tu conexión e inténtalo de nuevo',
      'invalid-email' => 'Revisa tu correo; debe verse como ana@hospital.com',
      'weak-password' ||
      'password-does-not-meet-requirements' =>
        'Elige una contraseña más segura',
      'user-disabled' => 'Esta cuenta está desactivada. Escríbenos y te ayudamos',
      _ => 'No pudimos continuar. Inténtalo de nuevo en un momento',
    };

/// Crear cuenta o iniciar sesión con correo y contraseña.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.aviso, this.conectar});

  /// Por qué la app no pudo revisar la sesión al abrir.
  final String? aviso;

  /// Deja Firebase listo antes de usarlo, por si falló al abrir la app.
  final Future<void> Function()? conectar;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static const _noCoinciden = 'Las contraseñas no coinciden';

  final _form = GlobalKey<FormState>();
  final _correo = TextEditingController();
  final _password = TextEditingController();
  final _confirmar = TextEditingController();
  final _focoPassword = FocusNode();
  final _focoConfirmar = FocusNode();

  bool _registro = false;
  bool _enviando = false;
  String? _error;
  String? _errorConfirmar;

  /// El último intento de registro falló porque el correo ya tiene cuenta.
  bool _yaRegistrado = false;

  /// "Mantener mi sesión iniciada". Nulo mientras se lee la última elección.
  bool? _mantener;

  @override
  void initState() {
    super.initState();
    _focoPassword.addListener(_revisarAlSalir);
    _focoConfirmar.addListener(_revisarAlSalir);
    _leerMantener();
  }

  Future<void> _leerMantener() async {
    final guardado = await MantenerSesion.leer();
    if (mounted && _mantener == null) setState(() => _mantener = guardado);
  }

  @override
  void dispose() {
    for (final c in [_correo, _password, _confirmar]) {
      c.dispose();
    }
    _focoPassword.dispose();
    _focoConfirmar.dispose();
    super.dispose();
  }

  /// Compara las contraseñas al salir de un campo, no mientras se escribe.
  void _revisarAlSalir() {
    if (!_registro || _focoConfirmar.hasFocus || _focoPassword.hasFocus) return;
    if (_confirmar.text.isEmpty) return;
    setState(() => _errorConfirmar =
        _confirmar.text == _password.text ? null : _noCoinciden);
  }

  void _cambiarModo(bool registro) => setState(() {
        _registro = registro;
        _error = null;
        _yaRegistrado = false;
        _errorConfirmar = null;
        _confirmar.clear();
      });

  void _mostrarError(Object e) {
    final codigo = switch (e) {
      FirebaseAuthException() => e.code,
      TimeoutException() => 'network-request-failed',
      _ => '',
    };
    debugPrint('[auth] ${codigo.isEmpty ? e.runtimeType : codigo}');
    if (!mounted) return;
    setState(() {
      _error = mensajeErrorAuth(codigo);
      _yaRegistrado = codigo == 'email-already-in-use';
    });
  }

  /// Solo hace falta si el arranque falló.
  Future<void> _reconectar() async {
    if (widget.aviso != null) await widget.conectar?.call();
  }

  Future<void> _enviar() async {
    if (_enviando) return;
    final valido = _form.currentState!.validate();
    final coinciden = !_registro || _confirmar.text == _password.text;
    setState(() => _errorConfirmar = coinciden ? null : _noCoinciden);
    if (!valido || !coinciden) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _enviando = true;
      _error = null;
      _yaRegistrado = false;
    });
    final correo = _correo.text.trim();
    try {
      await _reconectar();
      final auth = FirebaseService.instance.auth;
      if (_registro) {
        await auth.createUserWithEmailAndPassword(
            email: correo, password: _password.text);
      } else {
        await MantenerSesion.aplicar(
                auth, _mantener ?? await MantenerSesion.leer())
            .timeout(limiteArranque);
        await auth.signInWithEmailAndPassword(
            email: correo, password: _password.text);
      }
    } catch (e) {
      _mostrarError(e);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _recuperar() async {
    final correo = _correo.text.trim();
    if (!correo.contains('@')) {
      setState(() => _error = 'Escribe tu correo para recuperar la contraseña');
      return;
    }
    setState(() => _error = null);
    try {
      await _reconectar();
      final auth = FirebaseService.instance.auth;
      await auth.setLanguageCode('es');
      await auth.sendPasswordResetEmail(email: correo);
    } catch (e) {
      // Si el correo no tiene cuenta se responde igual, para no revelarlo.
      if (e is! FirebaseAuthException || e.code != 'user-not-found') {
        _mostrarError(e);
        return;
      }
    }
    if (mounted) {
      mostrarMensaje(context,
          'Te enviamos un enlace para cambiarla; si no lo ves, revisa spam');
    }
  }

  InputDecoration _decoracion(IconData icono) => InputDecoration(
        prefixIcon: Icon(icono),
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
      );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: FondoAcceso(
        pie: '© 2026 iFix Medical Solutions',
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: LogoIfix(),
              ),
              const SizedBox(height: 24),
              Semantics(
                header: true,
                child: Text(
                  _registro ? 'Crear cuenta' : 'Iniciar sesión',
                  style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Recibe tu cotización en minutos.',
                style: TextStyle(color: IfixColors.onSurfaceVariant),
              ),
              if (widget.aviso != null) ...[
                const SizedBox(height: 16),
                Semantics(
                  liveRegion: true,
                  child: Aviso(
                    icono: Icons.info_outline,
                    titulo: widget.aviso!,
                    fondo: IfixColors.warning,
                    color: IfixColors.onWarning,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              _selector(t),
              const SizedBox(height: 20),
              ..._campos(),
              if (!_registro) ..._opcionesEntrar(),
              if (_error != null) ..._avisoError(),
              const SizedBox(height: 16),
              _botonEnviar(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _opcionesEntrar() => [
        const SizedBox(height: 8),
        CheckboxListTile(
          value: _mantener ?? true,
          onChanged:
              _enviando ? null : (v) => setState(() => _mantener = v ?? true),
          title: const Text('Mantener mi sesión iniciada',
              style: TextStyle(fontSize: 14)),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          horizontalTitleGap: 8,
          dense: true,        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _enviando ? null : _recuperar,
            style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4)),
            child: const Text('¿Olvidaste tu contraseña?'),
          ),
        ),
      ];

  Widget _botonEnviar() => FilledButton(
        onPressed: _enviando ? null : _enviar,
        child: _enviando
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      _registro ? 'CREAR CUENTA' : 'INGRESAR',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, letterSpacing: 0.8),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward, size: 18),
                ],
              ),
      );

  Widget _selector(TextTheme t) => SegmentedButton<bool>(
        showSelectedIcon: false,
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
          textStyle: WidgetStateProperty.resolveWith(
            (estados) => t.labelLarge?.copyWith(
              fontWeight: estados.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w400,
            ),
          ),
        ),
        segments: const [
          ButtonSegment(value: false, label: Text('Iniciar sesión')),
          ButtonSegment(value: true, label: Text('Crear cuenta')),
        ],
        selected: {_registro},
        onSelectionChanged: _enviando ? null : (s) => _cambiarModo(s.first),
      );

  List<Widget> _campos() => [
        CampoEtiquetado(
          etiqueta: 'Correo electrónico',
          child: CampoCorreo(
            key: ValueKey('correo_$_registro'),
            controller: _correo,
            enabled: !_enviando,
            decoration: _decoracion(Icons.mail_outline),
            onEditingComplete: _focoPassword.requestFocus,
            // Al entrar no se exige de más: la cuenta ya existe.
            validator: _registro
                ? validarCorreo
                : (v) => (v == null || !v.contains('@'))
                    ? 'Escribe un correo válido'
                    : null,
          ),
        ),
        const SizedBox(height: 16),
        CampoEtiquetado(
          etiqueta: 'Contraseña',
          child: _CampoContrasena(
            key: ValueKey('password_$_registro'),
            controller: _password,
            foco: _focoPassword,
            activo: !_enviando,
            decoracion: _decoracion(Icons.lock_outline),
            nueva: _registro,
            ultimo: !_registro,
            alTerminar: _registro ? _focoConfirmar.requestFocus : _enviar,
            validator: _registro
                ? (v) => esContrasenaValida(v ?? '')
                    ? null
                    : 'Revisa lo que le falta a tu contraseña'
                : (v) =>
                    (v == null || v.length < 6) ? 'Mínimo 6 caracteres' : null,
          ),
        ),
        if (_registro) ...[
          const SizedBox(height: 8),
          _GuiaContrasena(_password),
          const SizedBox(height: 16),
          CampoEtiquetado(
            etiqueta: 'Confirmar contraseña',
            child: _CampoContrasena(
              controller: _confirmar,
              foco: _focoConfirmar,
              activo: !_enviando,
              decoracion: _decoracion(Icons.lock_outline)
                  .copyWith(errorText: _errorConfirmar),
              nueva: true,
              ultimo: true,
              alTerminar: _enviar,
              onChanged: (_) {
                if (_errorConfirmar != null) {
                  setState(() => _errorConfirmar = null);
                }
              },
            ),
          ),
        ],
      ];

  List<Widget> _avisoError() => [
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Text(_error!, style: const TextStyle(color: IfixColors.error)),
        ),
        if (_yaRegistrado)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => _cambiarModo(false),
              child: const Text('Inicia sesión'),
            ),
          ),
      ];
}

/// Campo de contraseña con su propio botón de mostrar u ocultar.
class _CampoContrasena extends StatefulWidget {
  const _CampoContrasena({
    super.key,
    required this.controller,
    required this.foco,
    required this.activo,
    required this.decoracion,
    required this.nueva,
    required this.ultimo,
    required this.alTerminar,
    this.validator,
    this.onChanged,
  });
  final TextEditingController controller;
  final FocusNode foco;
  final bool activo;
  final InputDecoration decoracion;

  /// Contraseña de una cuenta nueva (para el gestor de contraseñas).
  final bool nueva;
  final bool ultimo;
  final VoidCallback alTerminar;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;

  @override
  State<_CampoContrasena> createState() => _CampoContrasenaState();
}

class _CampoContrasenaState extends State<_CampoContrasena> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: widget.controller,
        focusNode: widget.foco,
        enabled: widget.activo,
        obscureText: !_visible,
        autofillHints: [
          widget.nueva ? AutofillHints.newPassword : AutofillHints.password,
        ],
        textInputAction:
            widget.ultimo ? TextInputAction.done : TextInputAction.next,
        // Reemplaza el salto automático, que iría al botón del ojo.
        onEditingComplete: widget.alTerminar,
        onChanged: widget.onChanged,
        validator: widget.validator,
        decoration: widget.decoracion.copyWith(
          suffixIcon: IconButton(
            tooltip: _visible ? 'Ocultar contraseña' : 'Mostrar contraseña',
            icon: Icon(_visible ? Icons.visibility_off : Icons.visibility),
            onPressed: () => setState(() => _visible = !_visible),
          ),
        ),
      );
}

/// Reglas de la contraseña que se van palomeando mientras se escribe.
class _GuiaContrasena extends StatelessWidget {
  const _GuiaContrasena(this.controller);
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: controller,
        builder: (_, valor, __) => Column(
          children: [
            for (final regla in reglasContrasena)
              _fila(regla.texto, regla.cumple(valor.text)),
          ],
        ),
      );

  Widget _fila(String texto, bool cumple) {
    final color = cumple ? IfixColors.secondary : IfixColors.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
      child: Row(children: [
        Icon(
          cumple ? Icons.check : Icons.circle_outlined,
          size: 16,
          color: color,
          semanticLabel: cumple ? 'Listo' : 'Falta',
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            texto,
            style: TextStyle(
              fontSize: 14,
              color: color,
              fontWeight: cumple ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ]),
    );
  }
}
