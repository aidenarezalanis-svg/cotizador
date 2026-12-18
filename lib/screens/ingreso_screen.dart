import 'package:flutter/material.dart';

import '../models/modelos.dart';
import '../services/firebase_service.dart';
import '../widgets/comunes.dart';

/// Paso final: datos para que el ingeniero pueda entrar al hospital.
/// Devuelve `true` al confirmar.
class IngresoScreen extends StatefulWidget {
  const IngresoScreen({
    super.key,
    required this.cotizacion,
    required this.perfil,
  });
  final Cotizacion cotizacion;
  final Perfil perfil;

  @override
  State<IngresoScreen> createState() => _IngresoScreenState();
}

class _IngresoScreenState extends State<IngresoScreen> {
  final _form = GlobalKey<FormState>();
  late final _hospital =
      TextEditingController(text: widget.cotizacion.hospitalName);
  late final _contacto =
      TextEditingController(text: widget.perfil.displayName);
  final _ubicacion = TextEditingController();
  final _lugar = TextEditingController();
  final _instrucciones = TextEditingController();
  bool _enviando = false;

  @override
  void dispose() {
    for (final c in [_hospital, _contacto, _ubicacion, _lugar, _instrucciones]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _confirmar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _enviando = true);
    try {
      await FirebaseService.instance.confirmarIngreso(
        widget.cotizacion.id,
        hospital: _hospital.text,
        contacto: _contacto.text,
        ubicacion: _ubicacion.text,
        lugarAtencion: _lugar.text,
        instrucciones: _instrucciones.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _enviando = false);
        mostrarMensaje(context, 'No se pudieron guardar los datos: $e',
            error: true);
      }
    }
  }

  Widget _campo(TextEditingController c, String etiqueta,
          {String? ayuda, int lineas = 1, IconData? icono}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: c,
          maxLines: lineas,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: etiqueta,
            hintText: ayuda,
            prefixIcon: icono == null ? null : Icon(icono),
          ),
          validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Campo obligatorio' : null,
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Datos de ingreso')),
        body: Form(
          key: _form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Contenedor(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const LinearProgressIndicator(value: 1),
                  const SizedBox(height: 16),
                  Text('Folio ${widget.cotizacion.folio}',
                      style: const TextStyle(fontFamily: 'monospace')),
                  const SizedBox(height: 4),
                  Text(
                    '¿Cómo llega nuestro ingeniero?',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 16),
                  _campo(_hospital, 'Nombre del hospital',
                      icono: Icons.local_hospital_outlined),
                  _campo(_contacto, 'Persona de contacto',
                      ayuda: 'Nombre y teléfono',
                      icono: Icons.person_outline),
                  _campo(_ubicacion, 'Ubicación',
                      ayuda: 'Calle, número, colonia, ciudad',
                      icono: Icons.place_outlined),
                  _campo(_lugar, 'Lugar de atención',
                      ayuda: 'Ej. Imagenología, planta baja, sala 2',
                      icono: Icons.meeting_room_outlined),
                  _campo(_instrucciones, 'Datos o instrucciones de ingreso',
                      ayuda: 'Horario, acceso, identificación, equipo de protección...',
                      lineas: 4),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              onPressed: _enviando ? null : _confirmar,
              child: _enviando
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Confirmar y terminar'),
            ),
          ),
        ),
      );
}
