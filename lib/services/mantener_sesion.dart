import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// La casilla "Mantener mi sesión iniciada", recordada en este dispositivo.
///
/// En web lo resuelve el navegador (setPersistence). Android siempre guarda la
/// sesión, así que se cierra al volver a abrir la app.
class MantenerSesion {
  static const clave = 'mantener_sesion';

  static Future<bool> leer() async {
    try {
      final datos = await SharedPreferences.getInstance();
      return datos.getBool(clave) ?? true;
    } catch (e) {
      debugPrint('[sesión] no se pudo leer la casilla: $e');
      return true;
    }
  }

  /// Llamar justo antes de iniciar sesión. Si no se puede cumplir que la
  /// sesión NO se guarde, falla; en el otro caso se entra de todos modos.
  static Future<void> aplicar(
    FirebaseAuth auth,
    bool mantener, {
    bool web = kIsWeb,
  }) async {
    try {
      final datos = await SharedPreferences.getInstance();
      await datos.setBool(clave, mantener);
    } catch (e) {
      debugPrint('[sesión] no se pudo guardar la casilla: $e');
      if (!mantener && !web) rethrow;
    }
    if (!web) return;
    try {
      await auth
          .setPersistence(mantener ? Persistence.LOCAL : Persistence.SESSION);
    } catch (e) {
      debugPrint('[sesión] setPersistence falló: $e');
      if (!mantener) rethrow;
    }
  }

  /// Al abrir la app: en Android, cierra la sesión si la casilla se desmarcó.
  static Future<void> cerrarSiNoSeMantiene(
    FirebaseAuth Function() auth, {
    bool web = kIsWeb,
  }) async {
    if (web || await leer()) return;
    await auth().signOut();
  }
}
