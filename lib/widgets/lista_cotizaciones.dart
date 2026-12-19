import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/modelos.dart';
import '../theme.dart';
import 'comunes.dart';

/// Grupos de "Mis cotizaciones", en el orden en que se muestran.
enum GrupoCotizacion {
  respuesta('Necesitan tu respuesta'),
  revision('En revisión'),
  confirmadas('Confirmadas'),
  canceladas('Canceladas');

  const GrupoCotizacion(this.titulo);
  final String titulo;

  static GrupoCotizacion de(String estatus) => switch (estatus) {
        // Aceptada aún espera al cliente: faltan sus datos de ingreso.
        Estatus.generada || Estatus.aceptada => respuesta,
        Estatus.pendienteAsesor => revision,
        Estatus.confirmada => confirmadas,
        _ => canceladas,
      };
}

/// Agrupa sin cambiar el orden interno. Los grupos vacíos no aparecen.
Map<GrupoCotizacion, List<Cotizacion>> agruparCotizaciones(
    List<Cotizacion> lista) {
  final grupos = {
    for (final g in GrupoCotizacion.values)
      g: [
        for (final c in lista)
          if (GrupoCotizacion.de(c.status) == g) c,
      ],
  };
  return {
    for (final g in grupos.entries)
      if (g.value.isNotEmpty) g.key: g.value,
  };
}

/// Dice el estado y qué sigue, en palabras del cliente.
String fraseEstado(String estatus) => switch (estatus) {
      Estatus.generada => 'Esperando tu respuesta',
      Estatus.aceptada => 'Aceptada · faltan tus datos de ingreso',
      Estatus.pendienteAsesor => 'Un ingeniero de iFix la está revisando',
      Estatus.confirmada => 'Confirmada · te contactaremos para agendar',
      _ => 'Cancelada',
    };

/// "Preventivo de tomografía", "Correctivo de rayos X".
String tituloNatural(Cotizacion c) {
  final m = c.modalityLabel;
  final equipo = c.modalityId == 'otro' || m.isEmpty
      ? 'otro equipo'
      : m[0].toLowerCase() + m.substring(1);
  return '${c.servicioCorto} de $equipo';
}

/// "Hoy", "Ayer" o "18 dic" (con año si es de otro año).
String fechaRelativa(DateTime d, {DateTime? ahora}) {
  final hoy = ahora ?? DateTime.now();
  final dia = DateTime(d.year, d.month, d.day);
  if (dia == DateTime(hoy.year, hoy.month, hoy.day)) return 'Hoy';
  if (dia == DateTime(hoy.year, hoy.month, hoy.day - 1)) return 'Ayer';
  final completa = formatoFecha(d);
  return d.year == hoy.year
      ? completa.substring(0, completa.lastIndexOf(' '))
      : completa;
}

/// "$18,676"; solo lleva centavos si los hay.
String precioCorto(double v) => NumberFormat.currency(
      locale: 'es_MX',
      symbol: r'$',
      decimalDigits: (v * 100).round() % 100 == 0 ? 0 : 2,
    ).format(v);

/// Contenido de "Mis cotizaciones": grupos, buscador y estado vacío.
class ListaCotizaciones extends StatefulWidget {
  const ListaCotizaciones({
    super.key,
    required this.cotizaciones,
    required this.onAbrir,
    required this.onPedir,
  });
  final List<Cotizacion> cotizaciones;
  final ValueChanged<Cotizacion> onAbrir;
  final VoidCallback onPedir;

  /// Con esta cantidad o menos, el buscador estorba más de lo que ayuda.
  static const maximoSinBuscador = 5;

  @override
  State<ListaCotizaciones> createState() => _ListaCotizacionesState();
}

class _ListaCotizacionesState extends State<ListaCotizaciones> {
  String _busqueda = '';
  bool _verCanceladas = false;

  bool _coincide(Cotizacion c, String q) =>
      q.isEmpty ||
      [c.folio, c.brand, c.model, c.equipmentName, c.modalityLabel]
          .any((v) => v.toLowerCase().contains(q));

  @override
  Widget build(BuildContext context) {
    final todas = widget.cotizaciones;
    if (todas.isEmpty) return _Vacio(onPedir: widget.onPedir);

    final conBuscador = todas.length > ListaCotizaciones.maximoSinBuscador;
    final q = conBuscador ? _busqueda.trim().toLowerCase() : '';
    final grupos =
        agruparCotizaciones(todas.where((c) => _coincide(c, q)).toList());

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Contenedor(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (conBuscador) ...[
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Buscar folio, marca o equipo...',
                ),
                onChanged: (v) => setState(() => _busqueda = v),
              ),
              const SizedBox(height: 16),
            ],
            if (grupos.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No encontramos cotizaciones con esa búsqueda.',
                  textAlign: TextAlign.center,
                ),
              ),
            for (final MapEntry(key: grupo, value: lista) in grupos.entries)
              ..._grupo(grupo, lista, buscando: q.isNotEmpty),
          ],
        ),
      ),
    );
  }

  List<Widget> _grupo(GrupoCotizacion grupo, List<Cotizacion> lista,
      {required bool buscando}) {
    // Al buscar se muestran: si no, un resultado cancelado quedaría escondido.
    final plegable = grupo == GrupoCotizacion.canceladas && !buscando;
    return [
      if (plegable)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => _verCanceladas = !_verCanceladas),
            icon: Icon(_verCanceladas ? Icons.expand_less : Icons.expand_more),
            label: Text(_verCanceladas
                ? 'Ocultar canceladas (${lista.length})'
                : 'Ver canceladas (${lista.length})'),
          ),
        )
      else
        Semantics(
          header: true,
          child: TituloSeccion('${grupo.titulo} (${lista.length})'),
        ),
      if (!plegable || _verCanceladas)
        for (final c in lista)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TarjetaCotizacion(c: c, onTap: () => widget.onAbrir(c)),
          ),
      const SizedBox(height: 12),
    ];
  }
}

/// Tarjeta para el cliente: qué pidió, cuánto cuesta y qué sigue.
class TarjetaCotizacion extends StatelessWidget {
  const TarjetaCotizacion({super.key, required this.c, required this.onTap});
  final Cotizacion c;
  final VoidCallback onTap;

  static const _secundario =
      TextStyle(fontSize: 14, color: IfixColors.onSurfaceVariant);

  @override
  Widget build(BuildContext context) {
    final (icono, color) = switch (GrupoCotizacion.de(c.status)) {
      GrupoCotizacion.respuesta => (
          Icons.mark_chat_unread_outlined,
          IfixColors.primary
        ),
      GrupoCotizacion.revision => (
          Icons.engineering_outlined,
          IfixColors.onWarning
        ),
      GrupoCotizacion.confirmadas => (
          Icons.event_available_outlined,
          IfixColors.onSuccess
        ),
      GrupoCotizacion.canceladas => (
          Icons.cancel_outlined,
          IfixColors.onSurfaceVariant
        ),
    };
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tituloNatural(c),
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                [c.brand, c.model].where((v) => v.isNotEmpty).join(' · '),
                style: const TextStyle(fontSize: 15),
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: _precio()),
                const SizedBox(width: 8),
                Text(fechaRelativa(c.creada), style: _secundario),
              ]),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icono, size: 20, color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      fraseEstado(c.status),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text('Folio ${c.folio}', style: _secundario),
            ],
          ),
        ),
      ),
    );
  }

  Widget _precio() {
    if (c.status == Estatus.pendienteAsesor) {
      return const Text('Precio en camino',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600));
    }
    // Cancelada antes de tener precio: no hay nada que mostrar.
    if (c.total <= 0) return const SizedBox.shrink();
    return Text.rich(TextSpan(
      text: precioCorto(c.total),
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      children: [
        TextSpan(
          text: ' MXN',
          style: _secundario.copyWith(fontWeight: FontWeight.w400),
        ),
      ],
    ));
  }
}

class _Vacio extends StatelessWidget {
  const _Vacio({required this.onPedir});
  final VoidCallback onPedir;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.request_quote_outlined,
                  size: 88, color: IfixColors.cian),
              const SizedBox(height: 20),
              const Text(
                'Aún no tienes cotizaciones',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text(
                'Cuando pidas una, aquí verás en qué va',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 16, color: IfixColors.onSurfaceVariant),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: onPedir,
                child: const Text('Pedir una cotización'),
              ),
            ],
          ),
        ),
      );
}
