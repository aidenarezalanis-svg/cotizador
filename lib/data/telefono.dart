import 'package:flutter/services.dart';

final _mexicano = RegExp(r'^(\+52)?\d{10}$');
final _noDigito = RegExp(r'\D');

/// Deja el teléfono como se guarda en `telefonoContacto`: "4420000000", o
/// "+524420000000" si lleva lada de país. null si no es un número de México.
String? normalizarTelefono(String texto) {
  final t = texto.replaceAll(RegExp(r'[\s()-]'), '');
  return _mexicano.hasMatch(t) ? t : null;
}

/// Mensaje para el formulario; null si el teléfono está bien.
String? errorTelefono(String? texto) => normalizarTelefono(texto ?? '') == null
    ? 'Escribe un teléfono de 10 dígitos'
    : null;

/// "442 000 0000" o "+52 442 000 0000". También con el número a medias, para
/// usarse mientras se escribe.
String formatoTelefono(String texto) {
  final conLada = texto.trimLeft().startsWith('+');
  final digitos = texto.replaceAll(_noDigito, '');
  final corte = conLada ? digitos.length.clamp(0, 2) : 0;
  final numero = digitos.substring(corte);
  return [
    if (conLada) '+${digitos.substring(0, corte)}',
    if (numero.isNotEmpty) numero.substring(0, numero.length.clamp(0, 3)),
    if (numero.length > 3) numero.substring(3, numero.length.clamp(3, 6)),
    if (numero.length > 6) numero.substring(6),
  ].join(' ');
}

/// Da formato mientras se escribe, sin mover el cursor de su dígito.
class FormatoTelefono extends TextInputFormatter {
  /// No recorta a 10: un número con dígitos de más debe dar error, no
  /// guardarse incompleto.
  static const _maximoDigitos = 15;

  static final _significativo = RegExp(r'[\d+]');
  static final _textoInicial = RegExp(r'^[^\d+]+');

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final nuevo = newValue.text;
    if (nuevo.replaceAll(_noDigito, '').length > _maximoDigitos) {
      return oldValue;
    }
    final texto = formatoTelefono(nuevo.replaceFirst(_textoInicial, ''));
    final cursor = newValue.selection.end;
    var faltan = _significativo
        .allMatches(cursor < 0 ? nuevo : nuevo.substring(0, cursor))
        .length;
    var posicion = 0;
    while (posicion < texto.length && faltan > 0) {
      if (_significativo.hasMatch(texto[posicion])) faltan--;
      posicion++;
    }
    return TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: posicion),
    );
  }
}
