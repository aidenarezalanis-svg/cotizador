import '../models/modelos.dart';
import 'telefono.dart';

/// Persona de contacto de una cotización, lista para mostrarse.
class Contacto {
  const Contacto(this.nombre, this.telefonos);

  /// Las cotizaciones anteriores no tienen `telefonoContacto`: el cliente
  /// escribía el teléfono, si acaso, junto al nombre.
  factory Contacto.deCotizacion(Cotizacion c) {
    final telefono = c.telefonoContacto ?? '';
    if (telefono.isEmpty) return Contacto.deTexto(c.ingresoContact ?? '');
    return Contacto(
        (c.ingresoContact ?? '').trim(), [formatoTelefono(telefono)]);
  }

  /// Busca los teléfonos dentro de un texto libre y los separa del nombre.
  factory Contacto.deTexto(String texto) {
    final t = texto.trim();
    final telefonos = telefonosEn(t);
    if (telefonos.isEmpty) return Contacto(t, const []);
    final antes = t.substring(0, t.indexOf(telefonos.first));
    final despues = telefonos.fold(
        t.substring(antes.length), (resto, tel) => resto.replaceFirst(tel, ''));
    // Con más texto después ("Ana 777… o Luis 555…") se deja completo.
    if (_letra.hasMatch(despues)) return Contacto(t, telefonos);
    return Contacto(antes.replaceFirst(_finDeNombre, ''), telefonos);
  }

  final String nombre;
  final List<String> telefonos;

  static final _letra = RegExp(r'\p{L}', unicode: true);

  /// Separadores y "tel." o "cel." que quedan entre el nombre y el número.
  static final _finDeNombre = RegExp(
      r'(?:(?:^|[\s,;:/·-]+)(?:tel[eé]fono|tel|celular|cel)\.?)?[\s,;:/(·-]*$',
      caseSensitive: false);
}

final _correo = RegExp(r'\S+@\S+');
final _telefono = RegExp(r'[+(]?\d[\d\s().-]{6,}\d');

/// Teléfonos escritos dentro de un texto libre ("Laura, 777 123 4567").
List<String> telefonosEn(String texto) => [
      // Los números de un correo no son un teléfono.
      for (final m in _telefono.allMatches(texto.replaceAll(_correo, ' ')))
        if (soloDigitos(m[0]!).length case >= 8 && <= 13)
          // "(777 123 4567)": el paréntesis envuelve a todo el número.
          m[0]!.contains(')') ? m[0]! : m[0]!.replaceFirst('(', ''),
    ];

/// Deja el teléfono como lo necesita un enlace tel:.
String soloDigitos(String telefono) =>
    telefono.replaceAll(RegExp(r'\D'), '');
