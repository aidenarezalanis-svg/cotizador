import 'package:flutter/material.dart';

import '../models/modelos.dart';
import '../services/firebase_service.dart';
import '../widgets/contenido_responsivo.dart';
import '../widgets/lista_cotizaciones.dart';
import 'detalle_screen.dart';

/// Mis cotizaciones: todas las del usuario, agrupadas por lo que sigue.
class FoliosScreen extends StatefulWidget {
  const FoliosScreen({super.key, required this.perfil, required this.onPedir});
  final Perfil perfil;

  /// Lleva a la pestaña donde se pide una cotización.
  final VoidCallback onPedir;

  @override
  State<FoliosScreen> createState() => _FoliosScreenState();
}

class _FoliosScreenState extends State<FoliosScreen> {
  late final Stream<List<Cotizacion>> _stream =
      FirebaseService.instance.misCotizaciones(widget.perfil.uid);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const EncabezadoResponsivo(
            ancho: Anchos.lista, title: Text('Mis cotizaciones')),
        body: StreamBuilder<List<Cotizacion>>(
          stream: _stream,
          builder: (context, snap) {
            if (snap.hasError) {
              return Center(child: Text('Error: ${snap.error}'));
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListaCotizaciones(
              cotizaciones: snap.data!,
              onPedir: widget.onPedir,
              onAbrir: (c) => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      DetalleScreen(cotizacionId: c.id, perfil: widget.perfil),
                ),
              ),
            );
          },
        ),
      );
}
