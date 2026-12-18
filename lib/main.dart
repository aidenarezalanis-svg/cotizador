import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'screens/auth_screen.dart';
import 'screens/home_shell.dart';
import 'theme.dart';
import 'widgets/comunes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const IfixApp());
}

class IfixApp extends StatelessWidget {
  const IfixApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'iFix Cotizador',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const AuthGate(),
      );
}

/// Muestra el inicio de sesión o la app según la sesión de Firebase Auth.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const PantallaCarga(texto: 'Iniciando iFix Cotizador...');
          }
          final user = snap.data;
          if (user == null) return const AuthScreen();
          return HomeShell(key: ValueKey(user.uid), user: user);
        },
      );
}
