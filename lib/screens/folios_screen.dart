import 'package:flutter/material.dart';

import '../models/modelos.dart';
import '../services/firebase_service.dart';
import '../widgets/comunes.dart';
import 'detalle_screen.dart';

/// Mis cotizaciones: todas las cotizaciones del usuario con búsqueda.
class FoliosScreen extends StatefulWidget {
  const FoliosScreen({super.key, required this.perfil});
  final Perfil perfil;

  @override
  State<FoliosScreen> createState() => _FoliosScreenState();
}

class _FoliosScreenState extends State<FoliosScreen> {
  late final Stream<List<Cotizacion>> _stream =
      FirebaseService.instance.misCotizaciones(widget.perfil.uid);
  String _busqueda = '';

  bool _coincide(Cotizacion c) {
    final q = _busqueda.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [c.folio, c.brand, c.model, c.equipmentName, c.modalityLabel]
        .any((v) => v.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mis cotizaciones')),
        body: StreamBuilder<List<Cotizacion>>(
          stream: _stream,
          builder: (context, snap) {
            if (snap.hasError) {
              return Center(child: Text('Error: ${snap.error}'));
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final lista = snap.data!.where(_coincide).toList();
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Contenedor(
                  child: TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Buscar folio, marca o equipo...',
                    ),
                    onChanged: (v) => setState(() => _busqueda = v),
                  ),
                ),
                const SizedBox(height: 12),
                if (lista.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('No hay folios.')),
                  ),
                for (final c in lista)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Contenedor(
                      child: TarjetaFolio(
                        c: c,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => DetalleScreen(
                                cotizacionId: c.id, perfil: widget.perfil),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      );
}
