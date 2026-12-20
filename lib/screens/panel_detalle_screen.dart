import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/catalogo.dart';
import '../data/contacto.dart';
import '../data/panel.dart';
import '../data/precio.dart';
import '../models/modelos.dart';
import '../services/correo_service.dart';
import '../services/firebase_service.dart';
import '../services/pdf_service.dart';
import '../theme.dart';
import '../widgets/comunes.dart';
import '../widgets/contenido_responsivo.dart';
import '../widgets/dos_columnas.dart';
import '../widgets/lista_cotizaciones.dart';

/// Panel iFix: detalle de una cotización y, si está en revisión,
/// el formulario para que el asesor ponga el precio y la envíe.
class PanelDetalleScreen extends StatefulWidget {
  const PanelDetalleScreen({
    super.key,
    required this.cotizacionId,
    required this.asesor,
  });
  final String cotizacionId;
  final Perfil asesor;

  @override
  State<PanelDetalleScreen> createState() => _PanelDetalleScreenState();
}

class _PanelDetalleScreenState extends State<PanelDetalleScreen> {
  static const _etiqueta =
      TextStyle(fontSize: 14, color: IfixColors.onSurfaceVariant);
  static final _numeros = [
    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
  ];

  late final Stream<Cotizacion?> _stream =
      FirebaseService.instance.cotizacion(widget.cotizacionId);

  final _form = GlobalKey<FormState>();
  final _seccionPrecio = GlobalKey();
  final _precio = TextEditingController();
  final _viaticosLabel = TextEditingController();
  final _viaticos = TextEditingController();
  final _nota = TextEditingController();
  bool _prellenado = false;
  bool _enviando = false;

  @override
  void dispose() {
    for (final c in [_precio, _viaticosLabel, _viaticos, _nota]) {
      c.dispose();
    }
    super.dispose();
  }

  static String _monto(double v) => formatoPrecio(v, decimales: true);

  double _num(String t) =>
      double.tryParse(t.replaceAll(',', '').replaceAll(r'$', '').trim()) ?? 0;

  ({double subtotal, double iva, double total}) get _totales {
    final subtotal = _num(_precio.text) + _num(_viaticos.text);
    final iva = (subtotal * ivaTasa * 100).roundToDouble() / 100;
    return (subtotal: subtotal, iva: iva, total: subtotal + iva);
  }

  void _prellenar(Cotizacion c) {
    if (_prellenado) return;
    _prellenado = true;
    final v = calcularViaticos(c.city);
    _viaticosLabel.text = v.label;
    _viaticos.text = v.precio.toStringAsFixed(0);
  }

  Future<void> _enviar(Cotizacion c) async {
    if (!_form.currentState!.validate()) {
      // El precio siempre está a la vista; este campo puede no estarlo.
      final seccion = _seccionPrecio.currentContext;
      if (_viaticosLabel.text.trim().isEmpty && seccion != null) {
        Scrollable.ensureVisible(seccion);
      }
      return;
    }
    setState(() => _enviando = true);
    final svc = FirebaseService.instance;
    try {
      await svc.cotizarComoAsesor(
        c.id,
        precio: _num(_precio.text),
        viaticosLabel: _viaticosLabel.text,
        viaticos: _num(_viaticos.text),
        elaboradoPor:
            '${widget.asesor.displayName.isEmpty ? 'Equipo iFix' : widget.asesor.displayName} (${widget.asesor.email})',
        nota: _nota.text,
      );
      final actualizada = await svc.obtenerCotizacion(c.id);
      String? errorCorreo;
      if (actualizada != null && correoConfigurado) {
        errorCorreo = await enviarCotizacionPorCorreo(
          actualizada,
          nombreCliente: actualizada.hospitalName,
        );
      }
      if (!mounted) return;
      mostrarMensaje(
        context,
        errorCorreo == null
            ? 'Cotización enviada al cliente.'
            : 'Cotización guardada, pero el correo falló: $errorCorreo',
        error: errorCorreo != null,
      );
    } catch (e) {
      if (mounted) {
        mostrarMensaje(context, mensajeAmigable(e, 'No pudimos guardar la cotización'), error: true);
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _verPdf(Cotizacion c) async {
    try {
      await compartirPdfCotizacion(
        c,
        nombreCliente: c.hospitalName,
      );
    } catch (e) {
      if (mounted) {
        mostrarMensaje(context, mensajeAmigable(e, 'No pudimos generar el PDF'),
            error: true);
      }
    }
  }

  Future<void> _reenviar(Cotizacion c) async {
    setState(() => _enviando = true);
    final error =
        await enviarCotizacionPorCorreo(c, nombreCliente: c.hospitalName);
    if (!mounted) return;
    setState(() => _enviando = false);
    if (error != null) debugPrint('[panel] reenvío: $error');
    mostrarMensaje(
      context,
      error == null
          ? 'Correo reenviado a ${c.notificationEmail}'
          : 'No pudimos reenviar el correo. Inténtalo de nuevo en un momento.',
      error: error != null,
    );
  }

  Future<void> _copiarFolio(Cotizacion c) async {
    await Clipboard.setData(ClipboardData(text: c.folio));
    if (mounted) mostrarMensaje(context, 'Folio copiado');
  }

  Future<void> _abrirEnlace(Uri enlace) async {
    var abierto = false;
    try {
      abierto = await launchUrl(enlace);
    } catch (e) {
      debugPrint('[panel] no se pudo abrir ${enlace.scheme}: $e');
    }
    if (!abierto && mounted) {
      mostrarMensaje(
          context, 'No encontramos una app para abrirlo en este dispositivo.',
          error: true);
    }
  }

  Widget _acciones(Cotizacion c) {
    final acciones = accionesDe(c);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (acciones.contains(AccionDetalle.verPdf)) ...[
            FilledButton.icon(
              onPressed: () => _verPdf(c),
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Ver PDF'),
            ),
            const SizedBox(height: 10),
          ],
          if (acciones.contains(AccionDetalle.reenviarCorreo)) ...[
            OutlinedButton.icon(
              onPressed: _enviando ? null : () => _reenviar(c),
              icon: _enviando
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.forward_to_inbox),
              label: const Text('Reenviar correo al cliente'),
            ),
            const SizedBox(height: 10),
          ],
          Wrap(spacing: 8, children: [
            TextButton.icon(
              onPressed: () => _copiarFolio(c),
              icon: const Icon(Icons.copy),
              label: const Text('Copiar folio'),
            ),
            TextButton.icon(
              onPressed: () => Navigator.of(context).pop(c.hospitalName),
              icon: const Icon(Icons.local_hospital_outlined),
              label: const Text('Ver más de este hospital'),
            ),
          ]),
        ],
      ),
    );
  }

  /// Dato que se toca para llamar o escribir.
  Widget _enlace(IconData icono, String etiqueta, String valor, Uri enlace) =>
      Semantics(
        link: true,
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icono, color: IfixColors.primary),
          title: Text(
            valor,
            style: const TextStyle(
              fontSize: 16,
              color: IfixColors.primary,
              decoration: TextDecoration.underline,
            ),
          ),
          subtitle: Text(etiqueta, style: _etiqueta),
          onTap: () => _abrirEnlace(enlace),
        ),
      );

  Widget _correo(Cotizacion c) => _enlace(
        Icons.mail_outline,
        'Correo',
        c.notificationEmail,
        Uri(
          scheme: 'mailto',
          path: c.notificationEmail,
          query: 'subject=${Uri.encodeComponent('Cotización ${c.folio}')}',
        ),
      );

  Widget _seccion(String titulo, List<Widget> hijos, {Key? key}) => Padding(
        key: key,
        padding: const EdgeInsets.only(bottom: 16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(titulo,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 10),
                ...hijos,
              ],
            ),
          ),
        ),
      );

  Widget _encabezado(Cotizacion c) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              c.folio,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: IfixColors.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text('Recibida el ${formatoFecha(c.creada)}', style: _etiqueta),
            const SizedBox(height: 10),
            EstadoEnFrase(c.status, paraAdmin: true),
          ],
        ),
      );

  Widget _equipoYFalla(Cotizacion c) => _seccion('Equipo y falla', [
        FilaDato('Servicio', tituloNatural(c)),
        FilaDato('Equipo', c.equipmentName),
        FilaDato('Marca / modelo', '${c.brand} ${c.model}'),
        if (!c.esPreventivo) ...[
          const SizedBox(height: 10),
          const Text('Falla reportada', style: _etiqueta),
          const SizedBox(height: 2),
          Text(c.problemDescription, style: const TextStyle(fontSize: 16)),
        ],
        if (c.photoUrls.isNotEmpty) ...[
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final f in c.photoUrls)
              FotoDataUrl(f, size: 96, ampliable: true),
          ]),
        ],
      ]);

  Widget _hospitalYContacto(Cotizacion c) => _seccion('Hospital y contacto', [
        FilaDato('Hospital', c.hospitalName),
        FilaDato('Ciudad', c.city),
        if (!_tieneIngreso(c)) _correo(c),
      ]);

  bool _tieneIngreso(Cotizacion c) =>
      FiltroPanel.confirmadas.incluye(c) &&
      (c.ingresoContact ?? '').trim().isNotEmpty;

  Widget _datosIngreso(Cotizacion c) {
    final contacto = Contacto.deCotizacion(c);
    return _seccion('Datos de ingreso', [
      if (contacto.nombre.isNotEmpty) FilaDato('Contacto', contacto.nombre),
      for (final telefono in contacto.telefonos)
        _enlace(
          Icons.phone_outlined,
          'Teléfono',
          telefono,
          Uri(
            scheme: 'tel',
            path: '${telefono.startsWith('+') ? '+' : ''}'
                '${soloDigitos(telefono)}',
          ),
        ),
      _correo(c),
      FilaDato('Ubicación', c.ingresoAddress ?? '—'),
      FilaDato('Lugar de atención', c.ingresoArea ?? '—'),
      const SizedBox(height: 6),
      const Text('Instrucciones', style: _etiqueta),
      const SizedBox(height: 2),
      Text(c.ingresoInstructions ?? '—'),
    ]);
  }

  Widget _precioFijo(Cotizacion c) => _seccion('Precio', [
        // Cancelada antes de que se cotizara.
        if (c.esManual)
          const Text('Sin precio')
        else ...[
          FilaDato(c.diagnosticConcept, _monto(c.diagnosticPrice)),
          FilaDato(c.travelLabel, _monto(c.travelPrice)),
          FilaDato('IVA (16 %)', _monto(c.iva)),
          const Divider(),
          FilaDato('Total', _monto(c.total), fuerte: true),
          const SizedBox(height: 8),
          Text(
            c.elaboradoPor == null
                ? 'Elaborada automáticamente con el catálogo'
                : 'Elaborada por ${c.elaboradoPor}',
            style: _etiqueta,
          ),
        ],
        if (c.notaAsesor != null) ...[
          const SizedBox(height: 6),
          Text('Nota: ${c.notaAsesor}'),
        ],
      ]);

  /// Lo que acompaña al precio, que se escribe en [_barraPrecio].
  Widget _precioEditable(Cotizacion c) {
    final t = _totales;
    return _seccion(key: _seccionPrecio, 'Precio', [
      Text(c.diagnosticConcept, style: _etiqueta),
      const SizedBox(height: 14),
      TextFormField(
        controller: _viaticosLabel,
        decoration: const InputDecoration(labelText: 'Concepto de viáticos'),
        validator: (v) =>
            (v == null || v.trim().isEmpty) ? 'Campo obligatorio' : null,
      ),
      const SizedBox(height: 14),
      TextFormField(
        controller: _viaticos,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: _numeros,
        decoration: const InputDecoration(
          labelText: 'Viáticos (MXN)',
          prefixText: r'$ ',
        ),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 14),
      TextFormField(
        controller: _nota,
        maxLines: 3,
        decoration: const InputDecoration(
          labelText: 'Nota para el cliente (opcional)',
          hintText: 'Refacciones incluidas, tiempo estimado, alcance...',
        ),
      ),
      const SizedBox(height: 14),
      FilaDato('Subtotal', _monto(t.subtotal)),
      FilaDato('IVA (16 %)', _monto(t.iva)),
      const Divider(),
      FilaDato('Total', _monto(t.total), fuerte: true),
    ]);
  }

  /// Precio y envío, siempre a la vista mientras la solicitud está pendiente.
  Widget _barraPrecio(Cotizacion c) => Material(
        color: Colors.white,
        elevation: 8,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 12),
            child: ContenidoResponsivo(
              ancho: Anchos.detalle(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _precio,
                          enabled: !_enviando,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: _numeros,
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w700),
                          decoration: const InputDecoration(
                            labelText: 'Precio sin IVA',
                            floatingLabelBehavior: FloatingLabelBehavior.always,
                            prefixText: r'$ ',
                            hintText: '0',
                            errorMaxLines: 2,
                          ),
                          validator: (v) => (v == null || _num(v) <= 0)
                              ? 'Escribe un monto mayor a 0'
                              : null,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(64, 56),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: _enviando ? null : () => _enviar(c),
                          child: _enviando
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Text('Enviar cotización',
                                  textAlign: TextAlign.center),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Total con viáticos e IVA: ${_monto(_totales.total)}',
                    style: const TextStyle(fontSize: 14),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  PreferredSizeWidget _barraTitulo(String titulo) => EncabezadoResponsivo(
      ancho: Anchos.detalle(context), title: Text(titulo));

  Widget _unaColumna(Cotizacion c, {required bool pendiente}) =>
      SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: ContenidoResponsivo(
          ancho: Anchos.formulario,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _encabezado(c),
              _acciones(c),
              if (_tieneIngreso(c)) _datosIngreso(c),
              _equipoYFalla(c),
              _hospitalYContacto(c),
              if (pendiente) _precioEditable(c) else _precioFijo(c),
            ],
          ),
        ),
      );

  Widget _dosColumnas(Cotizacion c, {required bool pendiente}) => DosColumnas(
        izquierda: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _encabezado(c),
            if (_tieneIngreso(c)) _datosIngreso(c),
            _equipoYFalla(c),
            _hospitalYContacto(c),
          ],
        ),
        derecha: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (pendiente) _precioEditable(c) else _precioFijo(c),
            _acciones(c),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => StreamBuilder<Cotizacion?>(
        stream: _stream,
        builder: (context, snap) {
          final c = snap.data;
          if (snap.hasError) {
            return Scaffold(
              appBar: _barraTitulo('Panel iFix'),
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    mensajeAmigable(
                        snap.error!, 'No pudimos abrir la cotización'),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            );
          }
          if (c == null) {
            return Scaffold(
              appBar: _barraTitulo('Panel iFix'),
              body: const Center(child: CircularProgressIndicator()),
            );
          }
          final pendiente = accionesDe(c).contains(AccionDetalle.cotizar);
          if (pendiente) _prellenar(c);

          return Scaffold(
            appBar:
                _barraTitulo(pendiente ? 'Cotizar solicitud' : 'Cotización'),
            // La barra va en el cuerpo para que el teclado no la tape.
            body: Form(
              key: _form,
              child: Column(children: [
                Expanded(
                  child: esEscritorio(context)
                      ? _dosColumnas(c, pendiente: pendiente)
                      : _unaColumna(c, pendiente: pendiente),
                ),
                if (pendiente) _barraPrecio(c),
              ]),
            ),
          );
        },
      );
}
