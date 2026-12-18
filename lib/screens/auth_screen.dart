import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/firebase_service.dart';
import '../theme.dart';
import '../widgets/comunes.dart';

/// Crear cuenta o iniciar sesión con correo y contraseña.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _hospital = TextEditingController();
  final _ciudad = TextEditingController();
  final _correo = TextEditingController();
  final _password = TextEditingController();

  bool _registro = false;
  bool _enviando = false;
  bool _verPassword = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_nombre, _hospital, _ciudad, _correo, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  String _mensajeError(FirebaseAuthException e) => switch (e.code) {
        'invalid-email' => 'El correo no es válido.',
        'user-not-found' ||
        'wrong-password' ||
        'invalid-credential' =>
          'Correo o contraseña incorrectos.',
        'email-already-in-use' =>
          'Ya existe una cuenta con ese correo. Inicia sesión.',
        'weak-password' => 'La contraseña debe tener al menos 6 caracteres.',
        'network-request-failed' => 'Sin conexión. Revisa tu internet.',
        'operation-not-allowed' =>
          'Activa "Correo/contraseña" en Firebase Authentication.',
        _ => 'No se pudo continuar (${e.code}).',
      };

  Future<void> _enviar() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _enviando = true;
      _error = null;
    });
    final svc = FirebaseService.instance;
    try {
      if (_registro) {
        svc.registroPendiente = DatosRegistro(
          nombre: _nombre.text,
          hospital: _hospital.text,
          ciudad: _ciudad.text,
        );
        final cred = await svc.auth.createUserWithEmailAndPassword(
          email: _correo.text.trim(),
          password: _password.text,
        );
        await cred.user?.updateDisplayName(_nombre.text.trim());
      } else {
        await svc.auth.signInWithEmailAndPassword(
          email: _correo.text.trim(),
          password: _password.text,
        );
      }
    } on FirebaseAuthException catch (e) {
      svc.registroPendiente = null;
      if (mounted) setState(() => _error = _mensajeError(e));
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _recuperar() async {
    final correo = _correo.text.trim();
    if (!correo.contains('@')) {
      setState(() => _error = 'Escribe tu correo para recuperar la contraseña.');
      return;
    }
    try {
      await FirebaseService.instance.auth.sendPasswordResetEmail(email: correo);
      if (mounted) {
        mostrarMensaje(context, 'Te enviamos un correo para restablecerla.');
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = _mensajeError(e));
    }
  }

  String? _requerido(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Campo obligatorio' : null;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
          child: Contenedor(
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      LogoIfix(),
                      SizedBox(width: 12),
                      Text('iFix',
                          style: TextStyle(
                              fontSize: 26, fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    _registro ? 'Crea tu cuenta' : 'Inicia sesión',
                    style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Cotiza el diagnóstico de tu equipo de imagenología y recibe tu cotización en minutos.',
                    style: TextStyle(color: IfixColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Iniciar sesión')),
                      ButtonSegment(value: true, label: Text('Crear cuenta')),
                    ],
                    selected: {_registro},
                    onSelectionChanged: (s) => setState(() {
                      _registro = s.first;
                      _error = null;
                    }),
                  ),
                  const SizedBox(height: 20),
                  if (_registro) ...[
                    TextFormField(
                      controller: _nombre,
                      decoration: const InputDecoration(
                          labelText: 'Tu nombre',
                          prefixIcon: Icon(Icons.person_outline)),
                      textInputAction: TextInputAction.next,
                      validator: _requerido,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _hospital,
                      decoration: const InputDecoration(
                          labelText: 'Hospital o clínica',
                          prefixIcon: Icon(Icons.local_hospital_outlined)),
                      textInputAction: TextInputAction.next,
                      validator: _requerido,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _ciudad,
                      decoration: const InputDecoration(
                          labelText: 'Ciudad',
                          prefixIcon: Icon(Icons.place_outlined)),
                      textInputAction: TextInputAction.next,
                      validator: _requerido,
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _correo,
                    decoration: const InputDecoration(
                        labelText: 'Correo',
                        prefixIcon: Icon(Icons.mail_outline)),
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    validator: (v) => (v == null || !v.contains('@'))
                        ? 'Escribe un correo válido'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _password,
                    obscureText: !_verPassword,
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(_verPassword
                            ? Icons.visibility_off
                            : Icons.visibility),
                        onPressed: () =>
                            setState(() => _verPassword = !_verPassword),
                      ),
                    ),
                    onFieldSubmitted: (_) => _enviar(),
                    validator: (v) => (v == null || v.length < 6)
                        ? 'Mínimo 6 caracteres'
                        : null,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!,
                        style: const TextStyle(color: IfixColors.error)),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _enviando ? null : _enviar,
                    child: _enviando
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(_registro ? 'Crear cuenta' : 'Entrar'),
                  ),
                  if (!_registro)
                    TextButton(
                      onPressed: _enviando ? null : _recuperar,
                      child: const Text('Olvidé mi contraseña'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
