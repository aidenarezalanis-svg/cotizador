import 'package:flutter/material.dart';

import '../models/modelos.dart';
import '../services/firebase_service.dart';
import '../theme.dart';
import '../widgets/comunes.dart';

/// Datos de la cuenta y del hospital; cerrar sesión.
class CuentaScreen extends StatefulWidget {
  const CuentaScreen({super.key, required this.perfil});
  final Perfil perfil;

  @override
  State<CuentaScreen> createState() => _CuentaScreenState();
}

class _CuentaScreenState extends State<CuentaScreen> {
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.perfil.displayName);
  late final _hospital =
      TextEditingController(text: widget.perfil.hospitalName);
  late final _correo =
      TextEditingController(text: widget.perfil.notificationEmail);
  late final _ciudad = TextEditingController(text: widget.perfil.city);
  bool _guardando = false;

  @override
  void dispose() {
    for (final c in [_nombre, _hospital, _correo, _ciudad]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _guardando = true);
    try {
      await FirebaseService.instance.actualizarPerfil(
        widget.perfil.uid,
        displayName: _nombre.text,
        hospitalName: _hospital.text,
        notificationEmail: _correo.text,
        city: _ciudad.text,
      );
      if (mounted) mostrarMensaje(context, 'Datos guardados.');
    } catch (e) {
      if (mounted) mostrarMensaje(context, mensajeAmigable(e, 'No pudimos guardar tus datos'), error: true);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  String? _requerido(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Campo obligatorio' : null;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Cuenta')),
        body: Form(
          key: _form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Contenedor(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: IfixColors.surfaceVariant,
                        child: Icon(Icons.person, color: IfixColors.primary),
                      ),
                      title: Text(widget.perfil.displayName),
                      subtitle: Text(widget.perfil.email),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const TituloSeccion('Datos del hospital'),
                  TextFormField(
                    controller: _nombre,
                    decoration: const InputDecoration(labelText: 'Tu nombre'),
                    validator: _requerido,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _hospital,
                    decoration: const InputDecoration(labelText: 'Hospital'),
                    validator: _requerido,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _correo,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                        labelText: 'Correo para cotizaciones'),
                    validator: (v) => (v == null || !v.contains('@'))
                        ? 'Correo no válido'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _ciudad,
                    decoration: const InputDecoration(labelText: 'Ciudad'),
                    validator: _requerido,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _guardando ? null : _guardar,
                    child: const Text('Guardar cambios'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => FirebaseService.instance.auth.signOut(),
                    icon: const Icon(Icons.logout),
                    label: const Text('Cerrar sesión'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
