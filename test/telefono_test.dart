import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ifix_cotizador/data/telefono.dart';

void main() {
  test('normaliza los teléfonos válidos', () {
    for (final (texto, guardado) in [
      ('4420000000', '4420000000'),
      ('442 000 0000', '4420000000'),
      (' 442-000-0000 ', '4420000000'),
      ('(442) 000 0000', '4420000000'),
      ('+524420000000', '+524420000000'),
      ('+52 442 000 0000', '+524420000000'),
    ]) {
      expect(normalizarTelefono(texto), guardado, reason: texto);
      expect(errorTelefono(texto), isNull, reason: texto);
    }
  });

  test('rechaza los inválidos', () {
    for (final texto in [
      null,
      '',
      '   ',
      '442 000 000',
      '442 000 00000',
      '524420000000',
      '+1 442 000 0000',
      '+52 442 000 000',
      '44200000OO',
      '4420000000 ext 2',
    ]) {
      expect(errorTelefono(texto), 'Escribe un teléfono de 10 dígitos',
          reason: '$texto');
    }
  });

  test('da formato, también a medias', () {
    for (final (texto, visto) in [
      ('', ''),
      ('442', '442'),
      ('4420', '442 0'),
      ('4420000000', '442 000 0000'),
      ('+', '+'),
      ('+5', '+5'),
      ('+524', '+52 4'),
      ('+524420000000', '+52 442 000 0000'),
    ]) {
      expect(formatoTelefono(texto), visto);
    }
  });

  group('al escribir', () {
    final formato = FormatoTelefono();
    TextEditingValue valor(String texto, [int? cursor]) => TextEditingValue(
        text: texto,
        selection: TextSelection.collapsed(offset: cursor ?? texto.length));

    test('tecla por tecla', () {
      for (final (teclas, visto) in [
        ('4421234567', '442 123 4567'),
        ('+524421234567', '+52 442 123 4567'),
        ('442-123 4567', '442 123 4567'),
      ]) {
        var v = valor('');
        for (final tecla in teclas.split('')) {
          v = formato.formatEditUpdate(v, valor('${v.text}$tecla'));
        }
        expect(v, valor(visto));
      }
    });

    test('corregir en medio no mueve el cursor de su dígito', () {
      // Se borró el 1 de "442 123 4567".
      expect(formato.formatEditUpdate(valor('442 123 4567', 5),
          valor('442 23 4567', 4)), valor('442 234 567', 3));
      // Se agregó un 9 después del primer 4.
      expect(formato.formatEditUpdate(valor('442 123', 1), valor('4942 123', 2)),
          valor('494 212 3', 2));
    });

    test('pegar con texto o con dígitos de más', () {
      expect(formato.formatEditUpdate(valor(''), valor('Tel: +52 4421234567')),
          valor('+52 442 123 4567'));
      // No se recorta a un número que parezca válido.
      final v = formato.formatEditUpdate(valor(''), valor('524421234567'));
      expect(errorTelefono(v.text), isNotNull);
    });
  });
}
