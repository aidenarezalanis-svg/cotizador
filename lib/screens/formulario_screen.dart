import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image_picker/image_picker.dart';

import '../data/catalogo.dart';
import '../data/precio.dart';
import '../models/modelos.dart';
import '../services/firebase_service.dart';
import '../theme.dart';
import '../widgets/comunes.dart';
import '../widgets/contenido_responsivo.dart';
import 'exito_screen.dart';

/// Asistente de solicitud: una pregunta por pantalla, con chips y datos
/// prellenados para que no se sienta como llenar un formulario.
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

enum _Paso { equipo, problema, fotos, ubicacion, resumen }

class _FormularioScreenState extends State<FormularioScreen> {
  final _pages = PageController();
  late final List<_Paso> _pasos = [
    _Paso.equipo,
    if (!widget.preventivo) _Paso.problema,
    if (!widget.preventivo) _Paso.fotos,
    _Paso.ubicacion,
    _Paso.resumen,
  ];
  int _i = 0;

  late final _equipo =
      TextEditingController(text: equipoGenerico(widget.modalidad));
  final _modelo = TextEditingController();
  final _falla = TextEditingController();
  late final _hospital = TextEditingController(text: widget.perfil.hospitalName);
  late final _ciudad = TextEditingController(text: widget.perfil.city);
  String? _marca;
  final List<String> _fotos = [];
  /// Si la cuenta no trae hospital o ciudad, se piden directo.
  late bool _editarUbicacion =
      widget.perfil.hospitalName.isEmpty || widget.perfil.city.isEmpty;
  bool _enviando = false;
  String? _pista;

  bool get _esOtro => widget.modalidad.id == 'otro';
  String get _marcaFinal => (_marca ?? '').trim();

  @override
  void dispose() {
    for (final c in [_equipo, _modelo, _falla, _hospital, _ciudad]) {
      c.dispose();
    }
    _pages.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ navegación

  /// Revisa el paso actual; devuelve una pista amable si falta algo.
  String? _validar(_Paso p) => switch (p) {
        _Paso.equipo when _esOtro && _equipo.text.trim().isEmpty =>
          'Cuéntanos qué equipo es para encontrar al especialista adecuado.',
        _Paso.equipo when _marcaFinal.isEmpty =>
          'Elige la marca. Si no aparece, escríbela en el buscador.',
        _Paso.equipo when _modelo.text.trim().isEmpty =>
          'Nos falta el modelo. Suele venir en una etiqueta del equipo.',
        _Paso.problema when _falla.text.trim().length < 5 =>
          'Cuéntanos en pocas palabras qué está pasando, o toca una de las opciones.',
        _Paso.fotos when _fotos.isEmpty =>
          'Agrega al menos una foto; con ella llegamos con lo necesario.',
        _Paso.ubicacion
            when _hospital.text.trim().isEmpty || _ciudad.text.trim().isEmpty =>
          'Necesitamos el hospital y la ciudad para calcular los viáticos.',
        _ => null,
      };

  void _siguiente() {
    final pista = _validar(_pasos[_i]);
    setState(() => _pista = pista);
    if (pista != null) return;
    FocusScope.of(context).unfocus();
    if (_i < _pasos.length - 1) {
      setState(() => _i++);
      _pages.animateToPage(_i,
          duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
    } else {
      _enviar();
    }
  }

  void _atras() {
    if (_i == 0) {
      Navigator.of(context).pop();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _i--;
      _pista = null;
    });
    _pages.animateToPage(_i,
        duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
  }

  void _irA(_Paso p) {
    final destino = _pasos.indexOf(p);
    if (destino < 0) return;
    setState(() {
      _i = destino;
      _pista = null;
    });
    _pages.animateToPage(destino,
        duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
  }

  /// Para pruebas: llena solo el paso que se está viendo.
  Future<void> _usarEjemplo() async {
    final m = widget.modalidad;
    final paso = _pasos[_i];
    String? foto;
    if (paso == _Paso.fotos) {
      if (_fotos.length >= 3) return;
      final datos = await rootBundle.load('assets/icono/icono_app.png');
      if (!mounted) return;
      foto = FirebaseService.aDataUrl(datos.buffer
          .asUint8List(datos.offsetInBytes, datos.lengthInBytes));
    }
    setState(() {
      switch (paso) {
        case _Paso.equipo:
          if (_esOtro) _equipo.text = m.defaultEquipo;
          _marca = m.defaultMarca;
          _modelo.text = m.defaultModelo;
        case _Paso.problema:
          _falla.text = m.defaultFalla;
        case _Paso.fotos:
          if (_fotos.length < 3) _fotos.add(foto!);
        case _Paso.ubicacion:
          _hospital.text = 'Hospital de Ejemplo';
          _ciudad.text = 'Cuernavaca';
        case _Paso.resumen:
          break;
      }
      _pista = null;
    });
  }

  Future<void> _elegirMarca() async {
    final elegida = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _BuscadorMarca(),
    );
    if (elegida != null && mounted) {
      setState(() {
        _marca = elegida;
        _pista = null;
      });
    }
  }

  // ------------------------------------------------------------------ fotos

  Future<void> _agregarFoto(ImageSource origen) async {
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
          mostrarMensaje(
              context, 'Esa foto es muy pesada. Prueba con otra o tómala de nuevo.',
              error: true);
        }
        return;
      }
      setState(() {
        _fotos.add(url);
        _pista = null;
      });
    } catch (e) {
      if (mounted) {
        mostrarMensaje(context, mensajeAmigable(e, 'No pudimos abrir la foto'),
            error: true);
      }
    }
  }

  // ----------------------------------------------------------------- enviar

  Future<void> _enviar() async {
    if (_enviando) return;
    setState(() => _enviando = true);
    try {
      final id = await FirebaseService.instance.crearCotizacion(
        widget.perfil.uid,
        EntradaCotizacion(
          seccion: widget.seccion,
          modalidad: widget.modalidad,
          equipo: _equipo.text.trim().isEmpty
              ? widget.modalidad.label
              : _equipo.text,
          marca: _marcaFinal,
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
          builder: (_) => ExitoScreen(
            cotizacionId: id,
            perfil: widget.perfil,
            automatica: widget.automatico,
          ),
        ),
        (route) => route.isFirst,
      );
    } catch (e) {
      if (mounted) {
        setState(() => _enviando = false);
        mostrarMensaje(
            context, mensajeAmigable(e, 'No pudimos enviar tu solicitud'),
            error: true);
      }
    }
  }

  // ------------------------------------------------------------------ pasos

  Widget _pagina(Widget hijo) => SingleChildScrollView(
        padding: const EdgeInsets.only(top: 8, bottom: 24),
        child: ContenidoResponsivo(
          ancho: Anchos.formulario,
          margenCelular: 20,
          child: hijo,
        ),
      );

  int get _total => _pasos.length;

  Widget _pasoEquipo() => _pagina(Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EncabezadoPaso(
            paso: 1,
            total: _total,
            pregunta: _esOtro
                ? '¿Qué equipo es?'
                : '¿De qué marca es tu equipo de ${widget.modalidad.label.toLowerCase()}?',
            ayuda: 'Con la marca y el modelo preparamos el servicio adecuado.',
          ),
          if (_esOtro) ...[
            TextField(
              controller: _equipo,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Ej. Arco en C, ultrasonido, inyector...',
              ),
              onChanged: (_) => setState(() => _pista = null),
            ),
            const SizedBox(height: 20),
            const Text('Marca', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
          ],
          Card(
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              leading: CircleAvatar(
                backgroundColor: IfixColors.surfaceVariant,
                child: Icon(
                  _marca == null ? Icons.search : Icons.check,
                  color: IfixColors.primary,
                ),
              ),
              title: Text(
                _marca ?? 'Buscar la marca',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: _marca == null
                      ? IfixColors.onSurfaceVariant
                      : IfixColors.onSurface,
                ),
              ),
              subtitle: Text(_marca == null
                  ? 'Escribe las primeras letras'
                  : 'Toca para cambiarla'),
              onTap: _elegirMarca,
            ),
          ),
          const SizedBox(height: 24),
          const Text('¿Y el modelo?',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(
            controller: _modelo,
            decoration: InputDecoration(
              hintText: 'Ej. ${widget.modalidad.defaultModelo}',
            ),
            onChanged: (_) => setState(() => _pista = null),
            onSubmitted: (_) => _siguiente(),
          ),
        ],
      ));

  Widget _pasoProblema() {
    final correctivo = esCorrectivo(widget.seccion.id);
    return _pagina(Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EncabezadoPaso(
          paso: _pasos.indexOf(_Paso.problema) + 1,
          total: _total,
          pregunta: correctivo
              ? '¿Qué hay que reparar?'
              : '¿Qué le está pasando al equipo?',
          ayuda: 'Toca lo que aplique o escríbelo con tus palabras.',
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in sintomasFrecuentes)
              ActionChip(
                avatar: Icon(
                  _falla.text.contains(s) ? Icons.check : Icons.add,
                  size: 16,
                ),
                label: Text(s),
                onPressed: () => setState(() {
                  if (_falla.text.contains(s)) return;
                  final actual = _falla.text.trim();
                  _falla.text = actual.isEmpty ? s : '$actual. $s';
                  _pista = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _falla,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: 'Ej. ${widget.modalidad.defaultFalla}',
            hintMaxLines: 4,
            hintStyle: const TextStyle(color: IfixColors.outline),
          ),
          onChanged: (_) => setState(() => _pista = null),
        ),
      ],
    ));
  }

  Widget _pasoFotos() => _pagina(Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EncabezadoPaso(
            paso: _pasos.indexOf(_Paso.fotos) + 1,
            total: _total,
            pregunta: 'Muéstranos el equipo',
            ayuda:
                'Una foto de la pantalla del error o de la etiqueta con el modelo nos ayuda a llegar con lo necesario. Hasta 3 fotos.',
          ),
          if (_fotos.length < 3)
            Row(children: [
              Expanded(
                child: _BotonFoto(
                  icono: Icons.photo_camera_outlined,
                  texto: 'Tomar foto',
                  onTap: () => _agregarFoto(ImageSource.camera),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _BotonFoto(
                  icono: Icons.photo_library_outlined,
                  texto: 'De la galería',
                  onTap: () => _agregarFoto(ImageSource.gallery),
                ),
              ),
            ]),
          if (_fotos.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              _fotos.length == 1
                  ? '¡Gracias! 1 foto agregada'
                  : '¡Gracias! ${_fotos.length} fotos agregadas',
              style: const TextStyle(
                  color: IfixColors.secondary, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _fotos.length; i++)
                  Stack(children: [
                    FotoDataUrl(_fotos[i], size: 100),
                    Positioned(
                      right: 2,
                      top: 2,
                      child: IconButton.filledTonal(
                        iconSize: 16,
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Quitar',
                        onPressed: () => setState(() => _fotos.removeAt(i)),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                  ]),
              ],
            ),
          ],
        ],
      ));

  Widget _pasoUbicacion() => _pagina(Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EncabezadoPaso(
            paso: _pasos.indexOf(_Paso.ubicacion) + 1,
            total: _total,
            pregunta: '¿Dónde está el equipo?',
            ayuda: 'Puede ser distinto al hospital de tu cuenta.',
          ),
          if (!_editarUbicacion)
            Card(
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: const CircleAvatar(
                  backgroundColor: IfixColors.surfaceVariant,
                  child: Icon(Icons.place, color: IfixColors.primary),
                ),
                title: Text(_hospital.text,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(_ciudad.text),
                trailing: TextButton(
                  onPressed: () => setState(() => _editarUbicacion = true),
                  child: const Text('Cambiar'),
                ),
              ),
            )
          else ...[
            TextField(
              controller: _hospital,
              decoration: const InputDecoration(
                labelText: 'Hospital o clínica',
                prefixIcon: Icon(Icons.local_hospital_outlined),
              ),
              onChanged: (_) => setState(() => _pista = null),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ciudad,
              decoration: const InputDecoration(
                labelText: 'Ciudad',
                prefixIcon: Icon(Icons.place_outlined),
              ),
              onChanged: (_) => setState(() => _pista = null),
            ),
          ],
        ],
      ));

  Widget _pasoResumen() {
    final m = widget.modalidad;
    final totales =
        calcularTotales(m, _ciudad.text, servicio: widget.seccion.id);
    Widget fila(String titulo, String valor, _Paso p) => ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(titulo,
              style: const TextStyle(
                  fontSize: 12, color: IfixColors.onSurfaceVariant)),
          subtitle: Text(valor,
              style: const TextStyle(fontSize: 15, color: IfixColors.onSurface)),
          trailing: IconButton(
            tooltip: 'Cambiar',
            icon: const Icon(Icons.edit_outlined, size: 20),
            onPressed: () => _irA(p),
          ),
        );

    return _pagina(Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EncabezadoPaso(
          paso: _total,
          total: _total,
          pregunta: '¿Todo bien?',
          ayuda: 'Revisa tu solicitud antes de enviarla.',
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(children: [
              fila('Servicio', '${widget.seccion.title} · ${m.label}',
                  _Paso.equipo),
              fila('Equipo', '${_equipo.text} · $_marcaFinal ${_modelo.text}',
                  _Paso.equipo),
              if (!widget.preventivo) ...[
                fila('Qué está pasando', _falla.text, _Paso.problema),
                fila('Fotos', '${_fotos.length} agregada(s)', _Paso.fotos),
              ],
              fila('Ubicación', '${_hospital.text}, ${_ciudad.text}',
                  _Paso.ubicacion),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: IfixColors.surfaceVariant,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: widget.automatico
                ? Column(children: [
                    FilaDato('Total estimado', formatoPrecio(totales.total),
                        fuerte: true),
                    const SizedBox(height: 4),
                    const Text(
                      'Con precios actuales del catálogo; incluye servicio, viáticos e IVA. Válida por $vigenciaDias días.',
                      style: TextStyle(
                          fontSize: 12, color: IfixColors.onSurfaceVariant),
                    ),
                  ])
                : const Row(children: [
                    Icon(Icons.support_agent, color: IfixColors.primary),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                          'Un asesor de iFix revisará tu caso y te enviará el precio por correo.'),
                    ),
                  ]),
          ),
        ),
      ],
    ));
  }

  Widget _construirPaso(_Paso p) => switch (p) {
        _Paso.equipo => _pasoEquipo(),
        _Paso.problema => _pasoProblema(),
        _Paso.fotos => _pasoFotos(),
        _Paso.ubicacion => _pasoUbicacion(),
        _Paso.resumen => _pasoResumen(),
      };

  @override
  Widget build(BuildContext context) {
    final ultimo = _i == _pasos.length - 1;
    return PopScope(
      canPop: _i == 0 && !_enviando,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_enviando) _atras();
      },
      child: Scaffold(
        appBar: EncabezadoResponsivo(
          ancho: Anchos.formulario,
          sangriaAcciones: ultimo ? 0 : 12,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _enviando ? null : _atras,
          ),
          title: Text('${widget.seccion.title} · ${widget.modalidad.label}'),
          actions: [
            if (!ultimo)
              IconButton(
                tooltip: 'Llenar este paso con datos de ejemplo',
                icon: const Icon(Icons.auto_fix_high_outlined),
                onPressed: _usarEjemplo,
              ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: (_i + 1) / _pasos.length),
              duration: const Duration(milliseconds: 300),
              builder: (_, v, __) => LinearProgressIndicator(value: v),
            ),
          ),
        ),
        body: PageView(
          controller: _pages,
          physics: const NeverScrollableScrollPhysics(),
          children: [for (final p in _pasos) _construirPaso(p)],
        ),
        bottomNavigationBar: BarraAcciones(
          ancho: Anchos.formulario,
          margenCelular: 20,
          arriba: 0,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_pista != null) PistaAmable(_pista!),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _enviando ? null : _siguiente,
                child: _enviando
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          ),
                          SizedBox(width: 10),
                          Text('Enviando...'),
                        ],
                      )
                    : Text(ultimo
                        ? (widget.automatico
                            ? 'Ver mi cotización'
                            : 'Enviar a un asesor')
                        : _pasos[_i] == _Paso.ubicacion && !_editarUbicacion
                            ? 'Sí, ahí está'
                            : 'Continuar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BotonFoto extends StatelessWidget {
  const _BotonFoto({
    required this.icono,
    required this.texto,
    required this.onTap,
  });
  final IconData icono;
  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: IfixColors.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Column(children: [
              Icon(icono, size: 36, color: IfixColors.primary),
              const SizedBox(height: 8),
              Text(texto, style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
}

/// Buscador de marcas: escala a cientos de opciones sin saturar la pantalla.
class _BuscadorMarca extends StatefulWidget {
  const _BuscadorMarca();

  @override
  State<_BuscadorMarca> createState() => _BuscadorMarcaState();
}

class _BuscadorMarcaState extends State<_BuscadorMarca> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = normalizar(_q.trim());
    final resultados = q.isEmpty
        ? marcasEquipo
        : marcasEquipo.where((m) => normalizar(m).contains(q)).toList();
    final exacta = resultados.any((m) => normalizar(m) == q);
    final alto = MediaQuery.of(context).size.height * 0.75;

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: alto,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: TextField(
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Buscar marca',
                ),
                onChanged: (v) => setState(() => _q = v),
                onSubmitted: (v) {
                  if (resultados.length == 1) {
                    Navigator.pop(context, resultados.first);
                  } else if (v.trim().isNotEmpty) {
                    Navigator.pop(context, v.trim());
                  }
                },
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  if (q.isNotEmpty && !exacta)
                    ListTile(
                      leading: const Icon(Icons.add_circle_outline,
                          color: IfixColors.primary),
                      title: Text('Usar "${_q.trim()}"'),
                      subtitle: const Text('Si tu marca no está en la lista'),
                      onTap: () => Navigator.pop(context, _q.trim()),
                    ),
                  if (q.isEmpty)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 4, 20, 4),
                      child: Text('Marcas más comunes',
                          style: TextStyle(
                              fontSize: 12,
                              color: IfixColors.onSurfaceVariant)),
                    ),
                  for (final m in resultados)
                    ListTile(
                      title: Text(m),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.pop(context, m),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
