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
}
