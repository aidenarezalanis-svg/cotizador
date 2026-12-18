import 'package:flutter/material.dart';

import '../data/catalogo.dart';
import '../models/modelos.dart';
import '../services/firebase_service.dart';
import '../theme.dart';
import '../widgets/comunes.dart';
import 'detalle_screen.dart';
import 'modalidad_screen.dart';

/// Menú de Cotizaciones: 6 secciones (solo Diagnóstico es real) + folios recientes.
class CotizacionesScreen extends StatefulWidget {
  const CotizacionesScreen({
    super.key,
    required this.perfil,
    required this.onVerFolios,
  });
  final Perfil perfil;
  final VoidCallback onVerFolios;

  @override
  State<CotizacionesScreen> createState() => _CotizacionesScreenState();
}

class _CotizacionesScreenState extends State<CotizacionesScreen> {
  late final Stream<List<Cotizacion>> _cotizaciones =
      FirebaseService.instance.misCotizaciones(widget.perfil.uid);

  void _abrirSeccion(SeccionCotizacion s) {
    if (s.disponible) {
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ModalidadScreen(perfil: widget.perfil, seccion: s),
      ));
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(s.icon, color: IfixColors.primary),
              const SizedBox(width: 8),
              Text(s.title,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
              const _Etiqueta('Próximamente'),
            ]),
            const SizedBox(height: 12),
            Text(s.proximamente),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.medical_services_outlined),
                label: const Text('Cotizar un diagnóstico'),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _abrirSeccion(secciones.first);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(children: [
          const LogoIfix(size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('iFix',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                Text(
                  widget.perfil.hospitalName,
                  style: const TextStyle(
                      fontSize: 12, color: IfixColors.onSurfaceVariant),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ]),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Contenedor(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Hola, ${widget.perfil.displayName.split(' ').first}',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text('¿Qué necesitas cotizar hoy?',
                  style: TextStyle(color: IfixColors.onSurfaceVariant)),
              const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.05,
                children: [
                  for (final s in secciones)
                    _TarjetaSeccion(s: s, onTap: () => _abrirSeccion(s)),
                ],
              ),
              const SizedBox(height: 24),
              Row(children: [
                const Expanded(child: TituloSeccion('Folios recientes')),
                TextButton(
                    onPressed: widget.onVerFolios,
                    child: const Text('Ver todos')),
              ]),
              StreamBuilder<List<Cotizacion>>(
                stream: _cotizaciones,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return Text('No se pudieron cargar tus folios: ${snap.error}');
                  }
                  if (!snap.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final recientes = snap.data!.take(3).toList();
                  if (recientes.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                            'Aún no tienes cotizaciones. Empieza con Diagnóstico.'),
                      ),
                    );
                  }
                  return Column(children: [
                    for (final c in recientes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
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
                  ]);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TarjetaSeccion extends StatelessWidget {
  const _TarjetaSeccion({required this.s, required this.onTap});
  final SeccionCotizacion s;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activa = s.disponible;
    return Card(
      color: activa ? IfixColors.primary : Colors.white,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(s.icon,
                    color: activa ? Colors.white : IfixColors.primary,
                    size: 28),
                const Spacer(),
                if (!activa) const _Etiqueta('Pronto'),
              ]),
              const Spacer(),
              Text(
                s.title,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: activa ? Colors.white : IfixColors.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                s.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: activa ? Colors.white70 : IfixColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Etiqueta extends StatelessWidget {
  const _Etiqueta(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: IfixColors.surfaceContainer,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(texto,
            style: const TextStyle(
                fontSize: 11, color: IfixColors.onSurfaceVariant)),
      );
}
