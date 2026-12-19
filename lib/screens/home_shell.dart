import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/modelos.dart';
import '../services/firebase_service.dart';
import '../widgets/barra_pestanas.dart';
import '../widgets/comunes.dart';
import 'cotizaciones_screen.dart';
import 'cuenta_screen.dart';
import 'folios_screen.dart';
import 'panel_screen.dart';

/// App con sesión iniciada: pestañas Cotizaciones, Mis cotizaciones y Cuenta.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.user});
  final User user;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late Future<void> _listo;
  late final Stream<Perfil?> _perfil =
      FirebaseService.instance.perfil(widget.user.uid);
  Perfil? _ultimoPerfil;
  bool _admin = false;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _listo = FirebaseService.instance.asegurarPerfil(widget.user);
    FirebaseService.instance.esAdmin(widget.user.uid).then((v) {
      if (mounted && v) setState(() => _admin = true);
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
        future: _listo,
        builder: (context, snap) {
          if (snap.hasError) {
            return _ErrorPerfil(
              error: '${snap.error}',
              onReintentar: () => setState(() {
                _listo = FirebaseService.instance.asegurarPerfil(widget.user);
              }),
            );
          }
          if (snap.connectionState != ConnectionState.done) {
            return const PantallaCarga(texto: 'Cargando tu hospital...');
          }
          return StreamBuilder<Perfil?>(
            stream: _perfil,
            builder: (context, ps) {
              final perfil = ps.data ?? _ultimoPerfil;
              _ultimoPerfil = perfil;
              if (perfil == null) {
                return const PantallaCarga(texto: 'Cargando tu hospital...');
              }
              final admin = _admin;
              if (!admin && _tab > 2) _tab = 0;
              final paginas = [
                CotizacionesScreen(
                  perfil: perfil,
                  onVerFolios: () => setState(() => _tab = 1),
                  onVerCuenta: () => setState(() => _tab = 2),
                ),
                FoliosScreen(
                  perfil: perfil,
                  onPedir: () => setState(() => _tab = 0),
                ),
                CuentaScreen(perfil: perfil),
                if (admin) PanelScreen(perfil: perfil),
              ];
              return Scaffold(
                body: IndexedStack(index: _tab, children: paginas),
                bottomNavigationBar: BarraPestanas(
                  activa: _tab,
                  onCambiar: (i) => setState(() => _tab = i),
                  pestanas: [
                    const PestanaBarra(
                      icono: Icons.request_quote_outlined,
                      iconoActivo: Icons.request_quote,
                      nombre: 'Cotizaciones',
                    ),
                    const PestanaBarra(
                      icono: Icons.receipt_long_outlined,
                      iconoActivo: Icons.receipt_long,
                      nombre: 'Mis cotizaciones',
                    ),
                    const PestanaBarra(
                      icono: Icons.person_outline,
                      iconoActivo: Icons.person,
                      nombre: 'Cuenta',
                    ),
                    if (admin)
                      const PestanaBarra(
                        icono: Icons.admin_panel_settings_outlined,
                        iconoActivo: Icons.admin_panel_settings,
                        nombre: 'Panel iFix',
                      ),
                  ],
                ),
              );
            },
          );
        },
      );
}

class _ErrorPerfil extends StatelessWidget {
  const _ErrorPerfil({required this.error, required this.onReintentar});
  final String error;
  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 40),
                const SizedBox(height: 12),
                const Text('No se pudo cargar tu perfil.',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(error, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                    onPressed: onReintentar, child: const Text('Reintentar')),
                TextButton(
                  onPressed: () => FirebaseService.instance.auth.signOut(),
                  child: const Text('Cerrar sesión'),
                ),
              ],
            ),
          ),
        ),
      );
}
