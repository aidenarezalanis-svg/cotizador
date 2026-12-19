/// Reglas para contraseñas de cuentas NUEVAS. El inicio de sesión no las usa:
/// las cuentas existentes siguen entrando con la suya.
class ReglaContrasena {
  const ReglaContrasena(this.texto, this.cumple);
  final String texto;
  final bool Function(String) cumple;
}

final List<ReglaContrasena> reglasContrasena = [
  ReglaContrasena('Mínimo 8 caracteres', (c) => c.length >= 8),
  ReglaContrasena(
      'Al menos una letra', RegExp(r'\p{L}', unicode: true).hasMatch),
  ReglaContrasena('Al menos un número', RegExp(r'\d').hasMatch),
];

bool esContrasenaValida(String c) => reglasContrasena.every((r) => r.cumple(c));
