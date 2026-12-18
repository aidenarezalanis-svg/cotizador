import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/modelos.dart';
import '../services/firebase_service.dart';
import '../widgets/comunes.dart';
import 'cotizaciones_screen.dart';
import 'cuenta_screen.dart';
import 'folios_screen.dart';
import 'panel_screen.dart';

/// App con sesión iniciada: pestañas Cotizaciones, Mis folios y Cuenta.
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
                ),
                FoliosScreen(perfil: perfil),
                CuentaScreen(perfil: perfil),
                if (admin) PanelScreen(perfil: perfil),
              ];
              return Scaffold(
                body: IndexedStack(index: _tab, children: paginas),
                bottomNavigationBar: NavigationBar(
                  selectedIndex: _tab,
                  onDestinationSelected: (i) => setState(() => _tab = i),
                  destinations: [
                    const NavigationDestination(
                      icon: Icon(Icons.request_quote_outlined),
                      selectedIcon: Icon(Icons.request_quote),
                      label: 'Cotizaciones',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.receipt_long_outlined),
                      selectedIcon: Icon(Icons.receipt_long),
                      label: 'Mis cotizaciones',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.person_outline),
                      selectedIcon: Icon(Icons.person),
                      label: 'Cuenta',
                    ),
                    if (admin)
                      const NavigationDestination(
                        icon: Icon(Icons.admin_panel_settings_outlined),
                        selectedIcon: Icon(Icons.admin_panel_settings),
                        label: 'Panel iFix',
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
