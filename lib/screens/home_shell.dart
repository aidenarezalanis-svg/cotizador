import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../arranque.dart';
import '../models/modelos.dart';
import '../services/firebase_service.dart';
import '../theme.dart';
import '../widgets/barra_pestanas.dart';
import '../widgets/comunes.dart';
import '../widgets/contenido_responsivo.dart';
import 'cotizaciones_screen.dart';
import 'cuenta_screen.dart';
import 'folios_screen.dart';
import 'panel_screen.dart';

/// App con sesión iniciada: Panel para los admins, vista de cliente para todos
/// los demás.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.user});
  final User user;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  /// Se completa con true si la cuenta es admin. La app espera la respuesta
  /// para abrir directo en su inicio.
  late Future<bool> _listo = _prepararConLimite();
  late final Stream<Perfil?> _perfil =
      FirebaseService.instance.perfil(widget.user.uid);
  Perfil? _ultimoPerfil;

  /// No se guarda: al abrir la app, el admin siempre empieza en el Panel.
  bool _vistaCliente = false;

  /// Sin internet, Firestore puede no responder nunca.
  Future<bool> _prepararConLimite() async {
    try {
      return await _preparar().timeout(limiteArranque);
    } catch (e) {
      pasoArranque('perfil: falló: $e');
      rethrow;
    }
  }

  Future<bool> _preparar() async {
    final svc = FirebaseService.instance;
    final uid = widget.user.uid;
    pasoArranque('perfil y rol: cargando');
    final admin = svc.esAdmin(uid);
    await svc.asegurarPerfil(widget.user);
    _ultimoPerfil = await svc.perfil(uid).firstWhere((p) => p != null);
    final esAdmin = await admin;
    pasoArranque('perfil y rol: listo (${esAdmin ? 'admin' : 'cliente'})');
    return esAdmin;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
        future: _listo,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const PantallaCarga(texto: 'Cargando tu hospital...');
          }
          if (snap.hasError) {
            return QuitarSplash(
              child: PantallaError(
                error: snap.error!,
                queIntentabamos: 'No pudimos cargar tu perfil',
                onReintentar: () => setState(() {
                  _listo = _prepararConLimite();
                }),
                onCerrarSesion: () => FirebaseService.instance.auth.signOut(),
              ),
            );
          }
          return StreamBuilder<Perfil?>(
            stream: _perfil,
            builder: (context, ps) {
              final perfil = ps.data ?? _ultimoPerfil;
              _ultimoPerfil = perfil;
              if (perfil == null) {
                return const PantallaCarga(texto: 'Cargando tu hospital...');
              }
              return QuitarSplash(
                  child: _inicio(perfil, admin: snap.data == true));
            },
          );
        },
      );

  Widget _inicio(Perfil perfil, {required bool admin}) {
    if (!admin) return _AppCliente(perfil: perfil);
    if (_vistaCliente) {
      return _VistaDeCliente(
        perfil: perfil,
        onVolver: () => setState(() => _vistaCliente = false),
      );
    }
    return _AppAdmin(
      perfil: perfil,
      onVistaCliente: () => setState(() => _vistaCliente = true),
    );
  }
}

const _pestanaCuenta = PestanaBarra(
  icono: Icons.person_outline,
  iconoActivo: Icons.person,
  nombre: 'Cuenta',
);

/// Lo que ve un cliente: Cotizaciones, Mis cotizaciones y Cuenta.
class _AppCliente extends StatefulWidget {
  const _AppCliente({required this.perfil});
  final Perfil perfil;

  @override
  State<_AppCliente> createState() => _AppClienteState();
}

class _AppClienteState extends State<_AppCliente> {
  int _tab = 0;

  void _ir(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _tab, children: [
          CotizacionesScreen(
            perfil: widget.perfil,
            onVerFolios: () => _ir(1),
            onVerCuenta: () => _ir(2),
          ),
          FoliosScreen(perfil: widget.perfil, onPedir: () => _ir(0)),
          CuentaScreen(perfil: widget.perfil),
        ]),
        bottomNavigationBar: BarraPestanas(
          activa: _tab,
          onCambiar: _ir,
          pestanas: const [
            PestanaBarra(
              icono: Icons.request_quote_outlined,
              iconoActivo: Icons.request_quote,
              nombre: 'Cotizaciones',
            ),
            PestanaBarra(
              icono: Icons.receipt_long_outlined,
              iconoActivo: Icons.receipt_long,
              nombre: 'Mis cotizaciones',
            ),
            _pestanaCuenta,
          ],
        ),
      );
}

/// Lo que ve un admin: Panel y Cuenta.
class _AppAdmin extends StatefulWidget {
  const _AppAdmin({required this.perfil, required this.onVistaCliente});
  final Perfil perfil;
  final VoidCallback onVistaCliente;

  @override
  State<_AppAdmin> createState() => _AppAdminState();
}

class _AppAdminState extends State<_AppAdmin> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _tab, children: [
          PanelScreen(
            perfil: widget.perfil,
            onVistaCliente: widget.onVistaCliente,
            onVerCuenta: () => setState(() => _tab = 1),
          ),
          CuentaScreen(perfil: widget.perfil),
        ]),
        bottomNavigationBar: BarraPestanas(
          activa: _tab,
          onCambiar: (i) => setState(() => _tab = i),
          pestanas: const [
            PestanaBarra(
              icono: Icons.dashboard_outlined,
              iconoActivo: Icons.dashboard,
              nombre: 'Panel',
            ),
            _pestanaCuenta,
          ],
        ),
      );
}

/// La app del cliente con una franja fija para volver al Panel. Tiene su
/// propio Navigator para que la franja siga visible al abrir otras pantallas.
class _VistaDeCliente extends StatefulWidget {
  const _VistaDeCliente({required this.perfil, required this.onVolver});
  final Perfil perfil;
  final VoidCallback onVolver;

  @override
  State<_VistaDeCliente> createState() => _VistaDeClienteState();
}

class _VistaDeClienteState extends State<_VistaDeCliente> {
  final _navegador = GlobalKey<NavigatorState>();

  /// "Atrás" cierra la pantalla abierta; si no hay ninguna, vuelve al Panel.
  Future<void> _atras() async {
    final cerro = await _navegador.currentState?.maybePop() ?? false;
    if (!cerro && mounted) widget.onVolver();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _atras();
        },
        child: Column(children: [
          _franja(),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: Navigator(
                key: _navegador,
                pages: [
                  MaterialPage(child: _AppCliente(perfil: widget.perfil)),
                ],
                onDidRemovePage: (_) {},
              ),
            ),
          ),
        ]),
      );

  Widget _franja() => Material(
        color: IfixColors.secondaryContainer,
        child: SafeArea(
          bottom: false,
          child: esCelular(context)
              ? Padding(
                  padding: const EdgeInsets.only(left: 16, right: 4),
                  child: _textoFranja(),
                )
              : ContenidoResponsivo(
                  ancho: Anchos.tablero, child: _textoFranja()),
        ),
      );

  Widget _textoFranja() => Row(children: [
        const Expanded(
          child: Text(
            'Estás en vista de cliente',
            style: TextStyle(fontSize: 14, color: IfixColors.onSuccess),
          ),
        ),
        TextButton(
          onPressed: widget.onVolver,
          child: const Text('Volver al panel'),
        ),
      ]);
}