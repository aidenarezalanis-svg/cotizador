import 'package:flutter/material.dart';

import '../data/catalogo.dart';
import '../data/precio.dart';
import '../models/modelos.dart';
import '../theme.dart';
import '../widgets/contenido_responsivo.dart';
import 'formulario_screen.dart';

/// Paso 1 de Diagnóstico: elegir la modalidad del equipo.
class ModalidadScreen extends StatefulWidget {
  const ModalidadScreen({
    super.key,
    required this.perfil,
    required this.seccion,
  });
  final Perfil perfil;

  /// Diagnóstico o Preventivo.
  final SeccionCotizacion seccion;

  @override
  State<ModalidadScreen> createState() => _ModalidadScreenState();
}

class _ModalidadScreenState extends State<ModalidadScreen> {
  Modalidad _elegida = modalidades[1];

  SliverGridDelegate _cuadricula(BuildContext context) {
    if (esCelular(context)) {
      return const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.1,
      );
    }
    return cuadriculaFija(
      context,
      columnas: esEscritorio(context) ? 3 : 2,
      alto: 150,
      fijo: 60,
      texto: 90,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: EncabezadoResponsivo(
        ancho: Anchos.formulario,
        title: Text('${widget.seccion.title} · Modalidad'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: ContenidoResponsivo(
          ancho: Anchos.formulario,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('¿Qué equipo necesitas revisar?',
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(
                esCorrectivo(widget.seccion.id)
                    ? 'Un asesor de iFix te enviará el precio.'
                    : 'Verás el precio desde ahora; sin sorpresas.',
                style: const TextStyle(color: IfixColors.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              GridView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: _cuadricula(context),
                children: [
                  for (final m in modalidades)
                    _TarjetaModalidad(
                      m: m,
                      precio: precioServicio(m, widget.seccion.id),
                      automatico: cotizaAutomatico(m, widget.seccion.id),
                      elegida: m.id == _elegida.id,
                      onTap: () => setState(() => _elegida = m),
                    ),
                ],
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
      bottomNavigationBar: BarraAcciones(
        ancho: Anchos.formulario,
        child: FilledButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => FormularioScreen(
              modalidad: _elegida,
              perfil: widget.perfil,
              seccion: widget.seccion,
            ),
          )),
          child: Text('Continuar con ${_elegida.label}'),
        ),
      ),
    );
  }
}

class _TarjetaModalidad extends StatelessWidget {
  const _TarjetaModalidad({
    required this.m,
    required this.precio,
    required this.automatico,
    required this.elegida,
    required this.onTap,
  });
  final Modalidad m;
  final double precio;
  final bool automatico;
  final bool elegida;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: elegida ? IfixColors.primary : IfixColors.outlineVariant,
            width: elegida ? 2 : 1,
          ),
        ),
        color: elegida ? IfixColors.surfaceVariant : Colors.white,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(m.icon, color: IfixColors.primary, size: 28),
                  const Spacer(),
                  if (elegida)
                    const Icon(Icons.check_circle, color: IfixColors.primary),
                ]),
                const Spacer(),
                Text(m.label,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
                Text(m.subtitle,
                    style: const TextStyle(
                        fontSize: 12, color: IfixColors.onSurfaceVariant)),
                const SizedBox(height: 4),
                Text(
                  automatico
                      ? 'Desde ${formatoPrecio(precio)}'
                      : 'Cotiza un asesor',
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      );
}
