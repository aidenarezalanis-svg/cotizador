import 'package:flutter/material.dart';

import '../data/telefono.dart';
import '../models/modelos.dart';
import '../services/firebase_service.dart';
import '../theme.dart';
import '../widgets/comunes.dart';
import '../widgets/contenido_responsivo.dart';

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
  final _telefono = TextEditingController();
  final _ubicacion = TextEditingController();
  final _lugar = TextEditingController();
  final _instrucciones = TextEditingController();
  bool _enviando = false;

  @override
  void dispose() {
    for (final c in [
      _hospital,
      _contacto,
      _telefono,
      _ubicacion,
      _lugar,
      _instrucciones,
    ]) {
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
        telefono: normalizarTelefono(_telefono.text)!,
        ubicacion: _ubicacion.text,
        lugarAtencion: _lugar.text,
        instrucciones: _instrucciones.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _enviando = false);
        mostrarMensaje(
            context, mensajeAmigable(e, 'No pudimos guardar tus datos'),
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
          validator: (v) => (v == null || v.trim().isEmpty)
              ? 'Nos falta este dato para que el ingeniero pueda llegar'
              : null,
        ),
      );

  Widget _campoTelefono() => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: _telefono,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumber],
          inputFormatters: [FormatoTelefono()],
          // El error sale al dejar el campo, no mientras se escribe.
          autovalidateMode: AutovalidateMode.onUnfocus,
          decoration: const InputDecoration(
            labelText: 'Teléfono del contacto',
            hintText: 'Ej. 442 000 0000',
            prefixIcon: Icon(Icons.phone_outlined),
          ),
          validator: errorTelefono,
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const EncabezadoResponsivo(
            ancho: Anchos.formulario, title: Text('Datos de ingreso')),
        body: Form(
          key: _form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: ContenidoResponsivo(
              ancho: Anchos.formulario,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Último paso',
                      style: TextStyle(
                          color: IfixColors.primary,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Text(
                    '¿Cómo llega nuestro ingeniero?',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Ya prellenamos lo que sabemos. Folio ${widget.cotizacion.folio}.',
                    style: const TextStyle(color: IfixColors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
                  _campo(_hospital, 'Nombre del hospital',
                      icono: Icons.local_hospital_outlined),
                  _campo(_contacto, 'Persona de contacto',
                      ayuda: 'Nombre y apellido',
                      icono: Icons.person_outline),
                  _campoTelefono(),
                  _campo(_ubicacion, 'Ubicación',
                      ayuda: 'Calle, número, colonia, ciudad',
                      icono: Icons.place_outlined),
                  _campo(_lugar, 'Lugar de atención',
                      ayuda: 'Ej. Imagenología, planta baja, sala 2',
                      icono: Icons.meeting_room_outlined),
                  _campo(_instrucciones, 'Instrucciones de ingreso',
                      ayuda: 'Horario, acceso, identificación, equipo de protección...',
                      lineas: 3),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in const [
                        'Entrada por recepción principal',
                        'Presentar identificación oficial',
                        'Horario de 8:00 a 18:00',
                        'Requiere equipo de protección',
                      ])
                        ActionChip(
                          avatar: const Icon(Icons.add, size: 16),
                          label: Text(s),
                          onPressed: () => setState(() {
                            if (_instrucciones.text.contains(s)) return;
                            final t = _instrucciones.text.trim();
                            _instrucciones.text = t.isEmpty ? s : '$t. $s';
                          }),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: BarraAcciones(
          ancho: Anchos.formulario,
          child: FilledButton(
            onPressed: _enviando ? null : _confirmar,
            child: _enviando
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Confirmar servicio'),
          ),
        ),
      );
}
