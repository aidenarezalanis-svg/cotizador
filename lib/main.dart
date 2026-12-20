import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'arranque.dart';
import 'firebase_options.dart';
import 'screens/auth_screen.dart';
import 'screens/home_shell.dart';
import 'services/mantener_sesion.dart';
import 'theme.dart';

void main() {
  pasoArranque('main');
  Splash.conservar(WidgetsFlutterBinding.ensureInitialized());
  runApp(const IfixApp());
}

class IfixApp extends StatelessWidget {
  const IfixApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'iFix Cotizador',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        // El inicio de sesión o la app, según la sesión de Firebase Auth.
        home: Arranque(
          iniciar: () => Firebase.initializeApp(
              options: DefaultFirebaseOptions.currentPlatform),
          antesDeSesion: () => MantenerSesion.cerrarSiNoSeMantiene(
              () => FirebaseAuth.instance),
          sesion: () => FirebaseAuth.instance.authStateChanges(),
          login: (aviso, conectar) =>
              AuthScreen(aviso: aviso, conectar: conectar),
          dentro: (user) => HomeShell(key: ValueKey(user.uid), user: user),
        ),
      );
}
