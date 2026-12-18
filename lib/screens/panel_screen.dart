import 'package:flutter/material.dart';

import '../data/catalogo.dart';
import '../models/modelos.dart';
import '../services/firebase_service.dart';
import '../theme.dart';
import '../widgets/comunes.dart';
import 'panel_detalle_screen.dart';

/// Panel iFix: todas las cotizaciones, con filtros, para el equipo interno.
class PanelScreen extends StatefulWidget {
  const PanelScreen({super.key, required this.perfil});
  final Perfil perfil;

  @override
  State<PanelScreen> createState() => _PanelScreenState();
}

class _PanelScreenState extends State<PanelScreen> {
  late final Stream<List<Cotizacion>> _stream =
      FirebaseService.instance.todasLasCotizaciones();

  String _servicio = 'todos';
  String _estatus = 'todos';
  String _modalidad = 'todas';
  String _busqueda = '';

  static const _servicios = {
    'todos': 'Todos',
    'diagnostico': 'Diagnóstico',
    'preventivo': 'Preventivo',
    'correctivo': 'Correctivo',
  };

  static const _estatusOpciones = {
    'todos': 'Todos',
    Estatus.pendienteAsesor: 'En revisión',
    Estatus.generada: 'Cotizada',
    Estatus.aceptada: 'Aceptada',
    Estatus.confirmada: 'Confirmada',
    Estatus.cancelada: 'Cancelada',
  };

  bool _pasa(Cotizacion c) {
    if (_servicio != 'todos' && c.serviceType != _servicio) return false;
    if (_estatus != 'todos' && c.status != _estatus) return false;
    if (_modalidad != 'todas' && c.modalityId != _modalidad) return false;
    final q = _busqueda.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [c.folio, c.hospitalName, c.city, c.brand, c.model, c.notificationEmail]
        .any((v) => v.toLowerCase().contains(q));
  }

  Widget _filtro(String titulo, Map<String, String> opciones, String actual,
          ValueChanged<String> onChanged) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            SizedBox(
              width: 72,
              child: Text(titulo,
                  style: const TextStyle(
                      fontSize: 12, color: IfixColors.onSurfaceVariant)),
            ),
            for (final e in opciones.entries)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(e.value),
                  selected: actual == e.key,
                  onSelected: (_) => onChanged(e.key),
                ),
              ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Panel iFix'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(widget.perfil.displayName,
                    style: const TextStyle(
                        fontSize: 12, color: IfixColors.onSurfaceVariant)),
              ),
            ),
          ],
        ),
        body: StreamBuilder<List<Cotizacion>>(
          stream: _stream,
          builder: (context, snap) {
            if (snap.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'No se pudieron cargar las cotizaciones.\n'
                    '¿Subiste las reglas nuevas y tu correo está en la lista de administradores?\n\n${snap.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final todas = snap.data!;
            final lista = todas.where(_pasa).toList();
            final enRevision =
                todas.where((c) => c.status == Estatus.pendienteAsesor).length;
            final aceptadas = todas
                .where((c) =>
                    c.status == Estatus.aceptada ||
                    c.status == Estatus.confirmada)
                .length;
            final montoAceptado = todas
                .where((c) =>
                    c.status == Estatus.aceptada ||
                    c.status == Estatus.confirmada)
                .fold<double>(0, (s, c) => s + c.total);

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Contenedor(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        _Indicador('Cotizaciones', '${todas.length}'),
                        const SizedBox(width: 8),
                        _Indicador('En revisión', '$enRevision',
                            resaltar: enRevision > 0),
                        const SizedBox(width: 8),
                        _Indicador('Aceptadas', '$aceptadas'),
                      ]),
                      const SizedBox(height: 8),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: FilaDato('Monto aceptado',
                              formatoMoneda(montoAceptado),
                              fuerte: true),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Folio, hospital, ciudad, marca o correo',
                        ),
                        onChanged: (v) => setState(() => _busqueda = v),
                      ),
                      const SizedBox(height: 12),
                      _filtro('Servicio', _servicios, _servicio,
                          (v) => setState(() => _servicio = v)),
                      _filtro('Estatus', _estatusOpciones, _estatus,
                          (v) => setState(() => _estatus = v)),
                      _filtro(
                        'Modalidad',
                        {
                          'todas': 'Todas',
                          for (final m in modalidades) m.id: m.label,
                        },
                        _modalidad,
                        (v) => setState(() => _modalidad = v),
                      ),
                      const SizedBox(height: 4),
                      Text('${lista.length} resultado(s)',
                          style: const TextStyle(
                              fontSize: 12,
                              color: IfixColors.onSurfaceVariant)),
                      const SizedBox(height: 8),
                      if (lista.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: Text('Sin cotizaciones.')),
                        ),
                      for (final c in lista)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: TarjetaFolio(
                            c: c,
                            subtitulo: '${c.hospitalName} · ${c.city}',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => PanelDetalleScreen(
                                  cotizacionId: c.id,
                                  asesor: widget.perfil,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      );
}

class _Indicador extends StatelessWidget {
  const _Indicador(this.titulo, this.valor, {this.resaltar = false});
  final String titulo;
  final String valor;
  final bool resaltar;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Card(
          color: resaltar ? IfixColors.warning : Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(valor,
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w700)),
                Text(titulo,
                    style: const TextStyle(
                        fontSize: 12, color: IfixColors.onSurfaceVariant)),
              ],
            ),
          ),
        ),
      );
}
