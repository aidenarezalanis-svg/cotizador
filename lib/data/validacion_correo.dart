/// Dominios mal escritos → el correcto. Para agregar otro, suma una línea.
const Map<String, String> dominiosCorregidos = {
  'gmial.com': 'gmail.com',
  'gmai.com': 'gmail.com',
  'gamil.com': 'gmail.com',
  'hotmial.com': 'hotmail.com',
  'hotmal.com': 'hotmail.com',
  'outlok.com': 'outlook.com',
  'yaho.com': 'yahoo.com',
};

/// algo@dominio.tld, sin espacios y con TLD de 2 letras o más.
/// No bloquea dominios de prueba (example.com, .test).
final _formato = RegExp(r'^[^\s@]+@(?:[A-Za-z0-9-]+\.)+[A-Za-z]{2,}$');

String? validarCorreo(String? correo) =>
    _formato.hasMatch((correo ?? '').trim())
        ? null
        : 'Revisa tu correo; debe verse como ana@hospital.com';

/// "ana@gmial.com" → "ana@gmail.com"; null si no hay nada que sugerir.
String? sugerirCorreo(String correo) {
  final limpio = correo.trim();
  final arroba = limpio.lastIndexOf('@');
  if (arroba < 1) return null;
  final dominio =
      dominiosCorregidos[limpio.substring(arroba + 1).toLowerCase()];
  return dominio == null ? null : '${limpio.substring(0, arroba)}@$dominio';
}
