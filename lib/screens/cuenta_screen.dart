import 'package:flutter/material.dart';

import '../models/modelos.dart';
import '../services/firebase_service.dart';
import '../theme.dart';
import '../widgets/comunes.dart';

/// Datos de la cuenta y del hospital (lectura o edición); cerrar sesión.
class CuentaScreen extends StatefulWidget {
  const CuentaScreen({super.key, required this.perfil});
  final Perfil perfil;

  @override
  State<CuentaScreen> createState() => _CuentaScreenState();
}

class _CuentaScreenState extends State<CuentaScreen> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _hospital = TextEditingController();
  final _correo = TextEditingController();
  final _ciudad = TextEditingController();
  bool _editando = false;
  bool _guardando = false;

  @override
  void dispose() {
    for (final c in [_nombre, _hospital, _correo, _ciudad]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Los campos siempre arrancan con lo guardado, así que cancelar una
  /// edición anterior no deja rastros.
  void _editar() {
    _nombre.text = widget.perfil.displayName;
    _hospital.text = widget.perfil.hospitalName;
    _correo.text = widget.perfil.notificationEmail;
    _ciudad.text = widget.perfil.city;
    setState(() => _editando = true);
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
      if (!mounted) return;
      setState(() => _editando = false);
      mostrarMensaje(context, 'Datos actualizados');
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
        body: Column(
          children: [
            Expanded(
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
                            child:
                                Icon(Icons.person, color: IfixColors.primary),
                          ),
                          title: Text(widget.perfil.displayName),
                          subtitle: Text(widget.perfil.email),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: _editando ? _edicion() : _lectura(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Fuera del scroll para que siempre quede a la vista.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Contenedor(
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => FirebaseService.instance.auth.signOut(),
                    icon: const Icon(Icons.logout),
                    label: const Text('Cerrar sesión'),
                  ),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _lectura() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const Expanded(child: TituloSeccion('Datos del hospital')),
            TextButton.icon(
              onPressed: _editar,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Editar'),
            ),
          ]),
          _Dato('Tu nombre', widget.perfil.displayName),
          _Dato('Hospital', widget.perfil.hospitalName),
          _Dato('Correo para cotizaciones', widget.perfil.notificationEmail),
          _Dato('Ciudad', widget.perfil.city),
        ],
      );

  Widget _edicion() => Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TituloSeccion('Datos del hospital'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _nombre,
              enabled: !_guardando,
              decoration: const InputDecoration(labelText: 'Tu nombre'),
              validator: _requerido,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _hospital,
              enabled: !_guardando,
              decoration: const InputDecoration(labelText: 'Hospital'),
              validator: _requerido,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _correo,
              enabled: !_guardando,
              keyboardType: TextInputType.emailAddress,
              decoration:
                  const InputDecoration(labelText: 'Correo para cotizaciones'),
              validator: (v) =>
                  (v == null || !v.contains('@')) ? 'Correo no válido' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _ciudad,
              enabled: !_guardando,
              decoration: const InputDecoration(labelText: 'Ciudad'),
              validator: _requerido,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _guardando ? null : _guardar,
              child: const Text('Guardar cambios'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed:
                  _guardando ? null : () => setState(() => _editando = false),
              child: const Text('Cancelar'),
            ),
          ],
        ),
      );
}

/// Dato fijo: etiqueta pequeña arriba y valor abajo.
class _Dato extends StatelessWidget {
  const _Dato(this.etiqueta, this.valor);
  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(etiqueta,
                style: const TextStyle(
                    fontSize: 12, color: IfixColors.onSurfaceVariant)),
            const SizedBox(height: 2),
            Text(valor.trim().isEmpty ? '—' : valor,
                style: const TextStyle(fontSize: 16)),
          ],
        ),
      );
}
