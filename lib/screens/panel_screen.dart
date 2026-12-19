import 'dart:async';

import 'package:flutter/material.dart';

import '../data/catalogo.dart';
import '../data/panel.dart';
import '../models/modelos.dart';
import '../services/firebase_service.dart';
import '../theme.dart';
import '../widgets/comunes.dart';
import '../widgets/fila_desvanecida.dart';
import '../widgets/lista_cotizaciones.dart';
import 'panel_detalle_screen.dart';

const _servicios = {
  'diagnostico': 'Diagnóstico',
  'preventivo': 'Preventivo',
  'correctivo': 'Correctivo',
};

/// Inicio del equipo interno: primero lo que necesita su atención y después
/// todas las cotizaciones, con búsqueda y filtros.
class PanelScreen extends StatefulWidget {
  const PanelScreen({
    super.key,
    required this.perfil,
    required this.onVistaCliente,
    required this.onVerCuenta,
  });
  final Perfil perfil;
  final VoidCallback onVistaCliente;
  final VoidCallback onVerCuenta;

  @override
  State<PanelScreen> createState() => _PanelScreenState();
}

class _PanelScreenState extends State<PanelScreen> {
  static const double _anchoMaximo = 900;

  late final StreamSubscription<List<Cotizacion>> _subPendientes;
  late final StreamSubscription<List<Cotizacion>> _subRecientes;

  /// null mientras cargan.
  List<Cotizacion>? _pendientes;
  List<Cotizacion>? _recientes;
  Object? _error;

  /// Conteos de Firestore; null si lo cargado ya es todo lo que hay.
  Map<FiltroPanel, int>? _conteos;
  int _ultimoConteo = 0;

  final _busqueda = TextEditingController();

  /// Para llevar la vista al filtro activo.
  final _filaFiltros = GlobalKey<FilaDesvanecidaState>();

  FiltroPanel _filtro = FiltroPanel.porCotizar;

  /// Dentro de "Confirmadas", solo las del mes (desde las tarjetas).
  bool _soloMes = false;
  String? _servicio;
  String? _modalidad;

  /// Desde "Ver más de este hospital", en el detalle.
  String? _hospital;

  bool get _filtrando =>
      _busqueda.text.trim().isNotEmpty ||
      _servicio != null ||
      _modalidad != null ||
      _hospital != null;

  /// Hay más cotizaciones en Firestore que las cargadas.
  bool get _hayMas =>
      (_recientes?.length ?? 0) >= FirebaseService.limiteRecientes;

  @override
  void initState() {
    super.initState();
    final svc = FirebaseService.instance;
    void fallo(Object e) => setState(() => _error = e);
    _subPendientes = svc.pendientesDeAsesor().listen((lista) {
      setState(() => _pendientes = lista);
      _contar();
    }, onError: fallo);
    _subRecientes = svc.todasLasCotizaciones().listen((lista) {
      setState(() => _recientes = lista);
      _contar();
    }, onError: fallo);
  }

  @override
  void dispose() {
    _subPendientes.cancel();
    _subRecientes.cancel();
    _busqueda.dispose();
    super.dispose();
  }

  /// Solo hace falta preguntar cuando no se cargó todo.
  Future<void> _contar() async {
    final intento = ++_ultimoConteo;
    if (!_hayMas) {
      setState(() => _conteos = null);
      return;
    }
    try {
      final conteos = await FirebaseService.instance.contarCotizaciones();
      if (mounted && intento == _ultimoConteo) {
        setState(() => _conteos = conteos);
      }
    } catch (e) {
      // Quedan los conteos de lo cargado (p. ej. sin internet).
      debugPrint('[panel] no se pudo contar: $e');
    }
  }

  void _elegir(FiltroPanel f) {
    setState(() {
      _filtro = f;
      _soloMes = false;
    });
    _verChip(f);
  }

  /// Después de redibujar: el chip activo mide distinto.
  void _verChip(FiltroPanel f) =>
      WidgetsBinding.instance.addPostFrameCallback(
          (_) => _filaFiltros.currentState?.mostrar(f.index));

  void _limpiarTodo() {
    _busqueda.clear();
    _servicio = null;
    _modalidad = null;
    _hospital = null;
  }

  /// Quita la búsqueda y lo demás para que la lista muestre justo lo pedido,
  /// y baja hasta ella.
  void _mostrar(FiltroPanel f, {bool soloMes = false, String? hospital}) {
    setState(() {
      _limpiarTodo();
      _filtro = f;
      _soloMes = soloMes;
      _hospital = hospital;
    });
    _verChip(f);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final destino = _filaFiltros.currentContext;
      if (destino == null) return;
      Scrollable.ensureVisible(
        destino,
        duration: MediaQuery.disableAnimationsOf(destino)
            ? Duration.zero
            : const Duration(milliseconds: 300),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  /// El detalle devuelve un hospital si se pidió ver más de él.
  Future<void> _abrir(Cotizacion c) async {
    final hospital = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) =>
            PanelDetalleScreen(cotizacionId: c.id, asesor: widget.perfil),
      ),
    );
    if (hospital != null && mounted) {
      _mostrar(FiltroPanel.todas, hospital: hospital);
    }
  }

  void _masFiltros() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _HojaFiltros(
          servicio: _servicio,
          modalidad: _modalidad,
          onCambiar: (servicio, modalidad) => setState(() {
            _servicio = servicio;
            _modalidad = modalidad;
          }),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          titleSpacing: 16,
          centerTitle: false,
          // Para que quepan el logo y el texto, también con letra grande.
          toolbarHeight: 72,
          title: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              LogoIfix(size: 34),
              SizedBox(height: 2),
              Text(
                'Panel de administración',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: IfixColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: [
            _MenuAdmin(
              perfil: widget.perfil,
              onVistaCliente: widget.onVistaCliente,
              onVerCuenta: widget.onVerCuenta,
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: _cuerpo(),
      );

  Widget _cuerpo() {
    final error = _error;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            mensajeAmigable(error, 'No pudimos cargar las cotizaciones'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16),
          ),
        ),
      );
    }
    final (pendientes, recientes) = (_pendientes, _recientes);
    if (pendientes == null || recientes == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return _contenido(unirConPendientes(pendientes, recientes));
  }

  Widget _contenido(List<Cotizacion> todas) {
    final ahora = DateTime.now();
    // Los conteos siguen a la búsqueda: dicen dónde están los resultados.
    final base = [
      for (final c in todas)
        if ((_servicio == null || c.serviceType == _servicio) &&
            (_modalidad == null || c.modalityId == _modalidad) &&
            (_hospital == null || mismoHospital(c, _hospital!)) &&
            coincideBusqueda(c, _busqueda.text))
          c,
    ];
    // Los de Firestore no saben de búsquedas: solo valen sin filtrar.
    final conteos = {
      ...contarPorFiltro(base),
      if (!_filtrando) ...?_conteos,
    };
    final lista = ordenarParaAdmin(base.where((c) =>
        _filtro.incluye(c) && (!_soloMes || confirmadaEnElMes(c, ahora))));

    // Las pendientes siempre están completas.
    final avisarLimite = _hayMas && _filtro != FiltroPanel.porCotizar;
    final filas = lista.isEmpty ? 1 : lista.length;

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      itemCount: 1 + filas + (avisarLimite ? 1 : 0),
      itemBuilder: (_, i) => Contenedor(
        anchoMaximo: _anchoMaximo,
        child: switch (i) {
          0 => _encabezado(todas, conteos, ahora),
          _ when i > filas => const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Aquí se muestran las ${FirebaseService.limiteRecientes} cotizaciones más recientes',
                textAlign: TextAlign.center,
                style:
                    TextStyle(fontSize: 14, color: IfixColors.onSurfaceVariant),
              ),
            ),
          _ when lista.isEmpty => _vacio(todas),
          _ => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: TarjetaCotizacion.admin(
                c: lista[i - 1],
                onTap: () => _abrir(lista[i - 1]),
              ),
            ),
        },
      ),
    );
  }

  Widget _encabezado(List<Cotizacion> todas, Map<FiltroPanel, int> conteos,
          DateTime ahora) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            saludoPara(widget.perfil.displayName),
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          _Tablero(
            resumen: ResumenPanel.de(todas,
                ahora: ahora, esperando: _conteos?[FiltroPanel.esperando]),
            ahora: ahora,
            onFiltrar: _mostrar,
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _busqueda,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Buscar folio, hospital, ciudad o equipo',
              hintStyle: const TextStyle(
                  fontSize: 14, color: IfixColors.onSurfaceVariant),
              suffixIcon: _busqueda.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Borrar búsqueda',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(_busqueda.clear),
                    ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          FilaDesvanecida(
            key: _filaFiltros,
            fondo: IfixColors.surface,
            children: [
              for (final f in FiltroPanel.values)
                _Opcion(
                  texto: '${f.nombre} (${conteos[f]})',
                  activa: f == _filtro,
                  onTap: () => _elegir(f),
                ),
            ],
          ),
          const SizedBox(height: 10),
          _botonMasFiltros(),
          if (_hospital != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: InputChip(
                avatar: const Icon(Icons.local_hospital_outlined,
                    color: IfixColors.primary),
                label: Text(_hospital!, overflow: TextOverflow.ellipsis),
                labelStyle:
                    const TextStyle(fontSize: 14, color: IfixColors.onSurface),
                deleteButtonTooltipMessage: 'Quitar hospital',
                onDeleted: () => setState(() => _hospital = null),
              ),
            ),
          ],
          if (_soloMes) _avisoMes(),
          const SizedBox(height: 16),
        ],
      );

  Widget _botonMasFiltros() {
    final activos = [_servicio, _modalidad].nonNulls.length;
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        onPressed: _masFiltros,
        icon: const Icon(Icons.tune, size: 20),
        label: Text(activos == 0 ? 'Más filtros' : 'Más filtros ($activos)'),
      ),
    );
  }

  Widget _avisoMes() => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('Solo las confirmadas este mes',
                style: TextStyle(fontSize: 14)),
            TextButton(
              onPressed: () => _elegir(FiltroPanel.confirmadas),
              child: const Text('Ver de todos los meses'),
            ),
          ],
        ),
      );

  Widget _vacio(List<Cotizacion> todas) {
    final (icono, titulo, texto) = _filtrando
        ? (
            Icons.search_off,
            'Sin resultados en "${_filtro.nombre}"',
            'Prueba con otra búsqueda o revisa los demás filtros'
          )
        : _filtro == FiltroPanel.porCotizar
            ? (
                Icons.task_alt,
                'Todo al día',
                'No hay correctivos esperando precio'
              )
            : (
                Icons.inbox_outlined,
                'Nada por aquí',
                'No hay cotizaciones en esta lista'
              );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      child: Column(children: [
        Icon(icono, size: 80, color: IfixColors.cian),
        const SizedBox(height: 16),
        Text(titulo,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(texto,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 16, color: IfixColors.onSurfaceVariant)),
        const SizedBox(height: 20),
        if (todas.isNotEmpty)
          OutlinedButton(
            onPressed: () {
              _limpiarTodo();
              _elegir(FiltroPanel.todas);
            },
            child: const Text('Ver todas'),
          ),
      ]),
    );
  }
}

/// Avatar del encabezado: abre lo que tiene que ver con la propia cuenta.
class _MenuAdmin extends StatelessWidget {
  const _MenuAdmin({
    required this.perfil,
    required this.onVistaCliente,
    required this.onVerCuenta,
  });
  final Perfil perfil;
  final VoidCallback onVistaCliente;
  final VoidCallback onVerCuenta;

  PopupMenuItem<VoidCallback> _opcion(
          IconData icono, String texto, VoidCallback accion) =>
      PopupMenuItem(
        value: accion,
        child: Row(children: [
          Icon(icono, color: IfixColors.primary),
          const SizedBox(width: 12),
          Flexible(child: Text(texto, style: const TextStyle(fontSize: 16))),
        ]),
      );

  @override
  Widget build(BuildContext context) => PopupMenuButton<VoidCallback>(
        tooltip: 'Tu menú',
        position: PopupMenuPosition.under,
        onSelected: (accion) => accion(),
        icon: CircleAvatar(
          radius: 18,
          backgroundColor: IfixColors.primary,
          child: Text(
            inicialDe(perfil),
            style: const TextStyle(
                fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white),
          ),
        ),
        itemBuilder: (_) => [
          _opcion(
              Icons.visibility_outlined, 'Vista de cliente', onVistaCliente),
          _opcion(Icons.person_outline, 'Mi cuenta', onVerCuenta),
          _opcion(Icons.logout, 'Cerrar sesión',
              () => FirebaseService.instance.auth.signOut()),
        ],
      );
}

/// Opción de un filtro: la activa va en azul marino con texto blanco.
class _Opcion extends StatelessWidget {
  const _Opcion({
    required this.texto,
    required this.activa,
    required this.onTap,
  });
  final String texto;
  final bool activa;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ChoiceChip(
        label: Text(texto),
        selected: activa,
        showCheckmark: false,
        backgroundColor: Colors.white,
        selectedColor: IfixColors.primary,
        labelStyle: TextStyle(
          fontSize: 14,
          fontWeight: activa ? FontWeight.w600 : FontWeight.w400,
          color: activa ? Colors.white : IfixColors.onSurface,
        ),
        onSelected: (_) => onTap(),
      );
}

/// Las 4 tarjetas de arriba: 2x2 en celular, una fila en pantallas anchas.
class _Tablero extends StatelessWidget {
  const _Tablero({
    required this.resumen,
    required this.ahora,
    required this.onFiltrar,
  });
  final ResumenPanel resumen;
  final DateTime ahora;
  final void Function(FiltroPanel, {bool soloMes}) onFiltrar;

  static const double _anchoUnaFila = 720;

  Widget _fila(List<Widget> tarjetas) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, t) in tarjetas.indexed) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(child: t),
            ],
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final masAntigua = resumen.masAntigua;
    final tarjetas = [
      _Indicador(
        titulo: 'Por cotizar',
        valor: masAntigua == null ? 'Todo al día' : '${resumen.porCotizar}',
        icono: masAntigua == null ? Icons.check : null,
        detalle: masAntigua == null
            ? null
            : 'La más antigua: ${haceCuanto(masAntigua, ahora: ahora)}',
        destacada: true,
        onTap: () => onFiltrar(FiltroPanel.porCotizar),
      ),
      _Indicador(
        titulo: 'Esperando al cliente',
        valor: '${resumen.esperando}',
        onTap: () => onFiltrar(FiltroPanel.esperando),
      ),
      _Indicador(
        titulo: 'Confirmadas este mes',
        valor: '${resumen.confirmadasMes}',
        onTap: () => onFiltrar(FiltroPanel.confirmadas, soloMes: true),
      ),
      _Indicador(
        titulo: 'Monto confirmado del mes',
        valor: precioEntero(resumen.montoMes),
        onTap: () => onFiltrar(FiltroPanel.confirmadas, soloMes: true),
      ),
    ];
    return LayoutBuilder(
      builder: (_, medidas) => medidas.maxWidth >= _anchoUnaFila
          ? _fila(tarjetas)
          : Column(children: [
              _fila(tarjetas.sublist(0, 2)),
              const SizedBox(height: 12),
              _fila(tarjetas.sublist(2)),
            ]),
    );
  }
}

class _Indicador extends StatelessWidget {
  const _Indicador({
    required this.titulo,
    required this.valor,
    required this.onTap,
    this.icono,
    this.detalle,
    this.destacada = false,
  });
  final String titulo;
  final String valor;
  final VoidCallback onTap;
  final IconData? icono;
  final String? detalle;
  final bool destacada;

  @override
  Widget build(BuildContext context) {
    final color = destacada ? Colors.white : IfixColors.onSurface;
    final suave = destacada ? Colors.white : IfixColors.onSurfaceVariant;
    return Card(
      color: destacada ? IfixColors.primary : Colors.white,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: TextStyle(fontSize: 14, color: suave)),
              const SizedBox(height: 8),
              // Un monto grande se encoge en vez de cortarse.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(children: [
                  if (icono != null) ...[
                    Icon(icono, size: 24, color: color),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    valor,
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: color),
                  ),
                ]),
              ),
              if (detalle != null) ...[
                const SizedBox(height: 6),
                Text(detalle!, style: TextStyle(fontSize: 14, color: suave)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Filtros secundarios: servicio y modalidad. Se aplican al tocarlos.
class _HojaFiltros extends StatefulWidget {
  const _HojaFiltros({
    required this.servicio,
    required this.modalidad,
    required this.onCambiar,
  });
  final String? servicio;
  final String? modalidad;
  final void Function(String? servicio, String? modalidad) onCambiar;

  @override
  State<_HojaFiltros> createState() => _HojaFiltrosState();
}

class _HojaFiltrosState extends State<_HojaFiltros> {
  late String? _servicio = widget.servicio;
  late String? _modalidad = widget.modalidad;

  void _cambiar(String? servicio, String? modalidad) {
    setState(() {
      _servicio = servicio;
      _modalidad = modalidad;
    });
    widget.onCambiar(servicio, modalidad);
  }

  /// Tocar la opción activa la quita.
  Widget _grupo(String titulo, Map<String, String> opciones, String? actual,
          ValueChanged<String?> onElegir) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TituloSeccion(titulo),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final MapEntry(:key, :value) in opciones.entries)
              _Opcion(
                texto: value,
                activa: key == actual,
                onTap: () => onElegir(key == actual ? null : key),
              ),
          ]),
          const SizedBox(height: 20),
        ],
      );

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _grupo('Servicio', _servicios, _servicio,
                  (v) => _cambiar(v, _modalidad)),
              _grupo(
                'Modalidad',
                {for (final m in modalidades) m.id: m.label},
                _modalidad,
                (v) => _cambiar(_servicio, v),
              ),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _servicio == null && _modalidad == null
                        ? null
                        : () => _cambiar(null, null),
                    child: const Text('Limpiar'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Listo'),
                  ),
                ),
              ]),
            ],
          ),
        ),
      );
}
