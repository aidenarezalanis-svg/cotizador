import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data/catalogo.dart';
import '../models/modelos.dart';
import '../services/firebase_service.dart';
import '../theme.dart';
import '../widgets/comunes.dart';
import 'detalle_screen.dart';

/// Paso 2 de Diagnóstico: datos del equipo, fotos, hospital y ubicación.
class FormularioScreen extends StatefulWidget {
  const FormularioScreen({
    super.key,
    required this.modalidad,
    required this.perfil,
    required this.seccion,
  });
  final Modalidad modalidad;
  final Perfil perfil;
  final SeccionCotizacion seccion;

  bool get preventivo => esPreventivo(seccion.id);
  bool get automatico => cotizaAutomatico(modalidad, seccion.id);

  @override
  State<FormularioScreen> createState() => _FormularioScreenState();
}

class _FormularioScreenState extends State<FormularioScreen> {
  final _form = GlobalKey<FormState>();
  final _equipo = TextEditingController();
  final _marca = TextEditingController();
  final _modelo = TextEditingController();
  final _falla = TextEditingController();
  late final _hospital = TextEditingController(text: widget.perfil.hospitalName);
  late final _ciudad = TextEditingController(text: widget.perfil.city);
  final List<String> _fotos = [];
  bool _enviando = false;

  @override
  void initState() {
    super.initState();
    _ciudad.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    for (final c in [_equipo, _marca, _modelo, _falla, _hospital, _ciudad]) {
      c.dispose();
    }
    super.dispose();
  }

  void _usarEjemplo() {
    final m = widget.modalidad;
    setState(() {
      _equipo.text = m.defaultEquipo;
      _marca.text = m.defaultMarca;
      _modelo.text = m.defaultModelo;
      if (!widget.preventivo) _falla.text = m.defaultFalla;
    });
  }

  Future<void> _agregarFoto() async {
    final origen = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Tomar foto'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Elegir de la galería'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (origen == null) return;

    try {
      final archivo = await ImagePicker().pickImage(
        source: origen,
        maxWidth: 480,
        maxHeight: 480,
        imageQuality: 45,
      );
      if (archivo == null) return;
      final url = FirebaseService.aDataUrl(await archivo.readAsBytes());
      if (url.length > FirebaseService.maxCaracteresFoto) {
        if (mounted) {
          mostrarMensaje(context, 'La foto pesa demasiado. Intenta con otra.',
              error: true);
        }
        return;
      }
      setState(() => _fotos.add(url));
    } catch (e) {
      if (mounted) {
        mostrarMensaje(context, 'No se pudo cargar la foto: $e', error: true);
      }
    }
  }

  Future<void> _enviar() async {
    if (!_form.currentState!.validate()) return;
    if (!widget.preventivo && _fotos.isEmpty) {
      mostrarMensaje(context, 'Agrega al menos una foto del equipo.',
          error: true);
      return;
    }
    setState(() => _enviando = true);
    try {
      final id = await FirebaseService.instance.crearCotizacion(
        widget.perfil.uid,
        EntradaCotizacion(
          seccion: widget.seccion,
          modalidad: widget.modalidad,
          equipo: _equipo.text,
          marca: _marca.text,
          modelo: _modelo.text,
          falla: _falla.text,
          fotos: widget.preventivo ? const [] : _fotos,
          hospital: _hospital.text,
          ciudad: _ciudad.text,
          correo: widget.perfil.notificationEmail,
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => DetalleScreen(
            cotizacionId: id,
            perfil: widget.perfil,
            recienCreada: true,
          ),
        ),
        (route) => route.isFirst,
      );
    } catch (e) {
      if (mounted) {
        setState(() => _enviando = false);
        mostrarMensaje(context, 'No se pudo generar la cotización: $e',
            error: true);
      }
    }
  }

  String? _requerido(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Campo obligatorio' : null;

  Widget _campo(TextEditingController c, String etiqueta,
          {String? ejemplo, int lineas = 1}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: c,
          maxLines: lineas,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: etiqueta, hintText: ejemplo),
          validator: _requerido,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final m = widget.modalidad;
    final preventivo = widget.preventivo;
    final totales =
        calcularTotales(m, _ciudad.text, servicio: widget.seccion.id);
    return Scaffold(
      appBar: AppBar(title: Text('${widget.seccion.title} · ${m.label}')),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Contenedor(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const LinearProgressIndicator(value: 2 / 3),
                const SizedBox(height: 16),
                Row(children: [
                  const Expanded(child: TituloSeccion('Equipo')),
                  TextButton.icon(
                    onPressed: _usarEjemplo,
                    icon: const Icon(Icons.auto_fix_high, size: 18),
                    label: const Text('Datos de ejemplo'),
                  ),
                ]),
                _campo(_equipo, 'Equipo', ejemplo: m.defaultEquipo),
                _campo(_marca, 'Marca', ejemplo: m.defaultMarca),
                _campo(_modelo, 'Modelo', ejemplo: m.defaultModelo),
                if (!preventivo) ...[
                _campo(
                    _falla,
                    esCorrectivo(widget.seccion.id)
                        ? 'Falla o intervención requerida'
                        : 'Descripción del problema',
                    ejemplo: 'Síntomas, códigos de error o falla reportada',
                    lineas: 3),
                const TituloSeccion('Fotos del equipo (1 a 3)'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = 0; i < _fotos.length; i++)
                      Stack(children: [
                        FotoDataUrl(_fotos[i]),
                        Positioned(
                          right: 0,
                          top: 0,
                          child: IconButton.filledTonal(
                            iconSize: 16,
                            visualDensity: VisualDensity.compact,
                            onPressed: () =>
                                setState(() => _fotos.removeAt(i)),
                            icon: const Icon(Icons.close),
                          ),
                        ),
                      ]),
                    if (_fotos.length < 3)
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: _agregarFoto,
                        child: Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: IfixColors.outline),
                          ),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_a_photo_outlined),
                              SizedBox(height: 4),
                              Text('Agregar', style: TextStyle(fontSize: 12)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                ],
                const TituloSeccion('Hospital y ubicación'),
                _campo(_hospital, 'Hospital'),
                _campo(_ciudad, 'Ciudad / ubicación'),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: widget.automatico
                        ? Column(children: [
                            FilaDato(conceptoServicio(m, widget.seccion.id),
                                formatoMoneda(totales.precioDiagnostico)),
                            FilaDato(totales.viaticosLabel,
                                formatoMoneda(totales.viaticos)),
                            FilaDato('IVA (16 %)', formatoMoneda(totales.iva)),
                            const Divider(),
                            FilaDato('Total estimado',
                                formatoMoneda(totales.total),
                                fuerte: true),
                          ])
                        : const Text(
                            'Esta solicitud la cotiza un asesor de iFix y te contactará por correo.'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: _enviando ? null : _enviar,
            child: _enviando
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(widget.automatico
                    ? 'Generar cotización'
                    : 'Enviar a un asesor'),
          ),
        ),
      ),
    );
  }
}
