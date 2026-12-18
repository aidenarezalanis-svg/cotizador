import 'dart:io';

import 'package:ifix_cotizador/widgets/comunes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ifix_cotizador/data/catalogo.dart';

void main() {
  test('siglas del hospital ignoran artículos y acentos', () {
    expect(siglasHospital('Hospital San Ángel Inn'), 'HSAI');
    expect(siglasHospital('Centro de Diagnóstico por Imagen'), 'CDI');
    expect(siglasHospital(''), 'CLI');
  });

  test('folio: servicio + modalidad + siglas + DDMMYY', () {
    final tc = modalidadPorId('tomografia');
    final base = folioBase(
      servicio: 'DX',
      modalidad: tc,
      hospital: 'Clínica Ángeles Río Grande',
      fecha: DateTime(2026, 12, 17),
    );
    expect(base, 'DXTCCARG171226');
    expect(folioConConsecutivo(base, 1), 'DXTCCARG171226');
    expect(folioConConsecutivo(base, 2), 'DXTCCARG171226-2');
  });

  test('totales: catálogo + viáticos + IVA 16 %', () {
    final t = calcularTotales(modalidadPorId('tomografia'), 'Cuernavaca, Morelos');
    expect(t.precioDiagnostico, 8500);
    expect(t.viaticos, 2100);
    expect(t.subtotal, 10600);
    expect(t.iva, 1696);
    expect(t.total, 12296);
  });

  test('Otro no genera cotización automática', () {
    final t = calcularTotales(modalidadPorId('otro'), 'CDMX');
    expect(t.total, 0);
  });

  test('preventivo: precio propio, código MP y folio MP', () {
    final tc = modalidadPorId('tomografia');
    final t = calcularTotales(tc, 'Cuernavaca', servicio: 'preventivo');
    expect(t.precioDiagnostico, 14000);
    expect(t.subtotal, 16100);
    expect(codigoServicio(tc, 'preventivo'), 'MP-TC-01');
    expect(conceptoServicio(tc, 'preventivo'),
        'Mantenimiento preventivo Tomografía (MP-TC-01)');
    final base = folioBase(
      servicio: seccionPorId('preventivo').folioPrefix,
      modalidad: tc,
      hospital: 'Clínica Ángeles Río Grande',
      fecha: DateTime(2026, 12, 16),
    );
    expect(base, 'MPTCCARG161226');
  });

  test('correctivo: lo cotiza un asesor, código MC y folio MC', () {
    final rm = modalidadPorId('resonancia');
    expect(cotizaAutomatico(rm, 'correctivo'), false);
    expect(calcularTotales(rm, 'CDMX', servicio: 'correctivo').total, 0);
    expect(codigoServicio(rm, 'correctivo'), 'MC-MR-01');
    final base = folioBase(
      servicio: seccionPorId('correctivo').folioPrefix,
      modalidad: rm,
      hospital: 'Centro de Diagnóstico por Imagen',
      fecha: DateTime(2026, 12, 18),
    );
    expect(base, 'MCMRCDI181226');
  });

  test('viáticos por zona', () {
    expect(calcularViaticos('CDMX').precio, 1200);
    expect(calcularViaticos('Querétaro').precio, 2100);
    expect(calcularViaticos('Monterrey').precio, 3200);
    expect(calcularViaticos('Mérida').precio, 3900);
  });

  test('los errores se explican sin tecnicismos', () {
    final red = mensajeAmigable(Exception('[cloud_firestore/unavailable]'),
        'No pudimos enviar tu solicitud');
    expect(red, contains('no hay internet'));
    expect(red, isNot(contains('cloud_firestore')));
    final permiso = mensajeAmigable(Exception('permission-denied'), 'No pudimos guardar');
    expect(permiso, contains('Cierra sesión'));
  });

  test('los precios de firestore.rules coinciden con el catálogo', () {
    // Si cambias un precio en catalogo.dart, esta prueba te avisa que también
    // hay que cambiarlo en firestore.rules (función precioCatalogo).
    final reglas = File('firestore.rules').readAsStringSync();
    Map<String, double> leer(String servicio) {
      final i = reglas.indexOf("'$servicio': {");
      final bloque = reglas.substring(i, reglas.indexOf('}', i));
      return {
        for (final m in RegExp(r"'(\w+)': (\d+)").allMatches(bloque))
          m.group(1)!: double.parse(m.group(2)!),
      };
    }

    final diag = leer('diagnostico');
    final prev = leer('preventivo');
    for (final m in modalidades.where((m) => m.autoQuote)) {
      expect(diag[m.id], m.precioBase, reason: 'diagnóstico ${m.id}');
      expect(prev[m.id], m.precioPreventivo, reason: 'preventivo ${m.id}');
    }
  });
}
