import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ifix_cotizador/data/precio.dart';
import 'package:ifix_cotizador/models/modelos.dart';
import 'package:ifix_cotizador/widgets/lista_cotizaciones.dart';

Cotizacion cotizacion(
  String id, {
  String status = Estatus.generada,
  String servicio = 'preventivo',
  String modalidad = 'tomografia',
  String modalidadLabel = 'Tomografía',
  double total = 18676,
}) =>
    Cotizacion(
      id: id,
      ownerId: 'cliente1',
      folio: 'FOLIO-$id',
      serviceType: servicio,
      modalityId: modalidad,
      modalityLabel: modalidadLabel,
      equipmentName: 'Tomógrafo',
      brand: 'Siemens',
      model: 'Somatom go.Up',
      problemDescription: 'Falla',
      photoUrls: const [],
      hospitalName: 'Hospital test',
      city: 'Cuernavaca',
      notificationEmail: 'cliente@hospital.mx',
      diagnosticConcept: 'Concepto',
      diagnosticCode: 'MP-TC-01',
      diagnosticPrice: 14000,
      travelLabel: 'Viáticos',
      travelPrice: 2100,
      subtotal: 16100,
      iva: 2576,
      total: total,
      status: status,
      creada: DateTime.now(),
    );

void main() {
  Future<void> abrir(
    WidgetTester t,
    List<Cotizacion> lista, {
    ValueChanged<Cotizacion>? onAbrir,
    VoidCallback? onPedir,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 2000);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListaCotizaciones(
          cotizaciones: lista,
          onAbrir: onAbrir ?? (_) {},
          onPedir: onPedir ?? () {},
        ),
      ),
    ));
  }

  group('Agrupación', () {
    test('ordena los grupos y conserva el orden dentro de cada uno', () {
      final grupos = agruparCotizaciones([
        cotizacion('1', status: Estatus.cancelada),
        cotizacion('2', status: Estatus.confirmada),
        cotizacion('3', status: Estatus.pendienteAsesor),
        cotizacion('4'),
        cotizacion('5', status: Estatus.aceptada),
        cotizacion('6'),
      ]);
      expect(grupos.keys, GrupoCotizacion.values);
      expect(
        [for (final g in grupos.values) g.map((c) => c.id).join()],
        ['456', '3', '2', '1'],
      );
    });

    test('no incluye grupos vacíos', () {
      expect(agruparCotizaciones([cotizacion('1')]).keys,
          [GrupoCotizacion.respuesta]);
      expect(agruparCotizaciones([]), isEmpty);
    });

    testWidgets('títulos con conteo y canceladas plegadas', (t) async {
      await abrir(t, [
        cotizacion('1'),
        cotizacion('2'),
        cotizacion('3', status: Estatus.cancelada),
      ]);
      expect(find.text('Necesitan tu respuesta (2)'), findsOneWidget);
      expect(find.textContaining('En revisión'), findsNothing);
      expect(find.text('Folio FOLIO-3'), findsNothing);

      await t.tap(find.text('Ver canceladas (1)'));
      await t.pumpAndSettle();
      expect(find.text('Folio FOLIO-3'), findsOneWidget);
    });
  });

  group('Textos', () {
    test('cada estado dice qué sigue', () {
      expect(fraseEstado(Estatus.generada), 'Esperando tu respuesta');
      expect(fraseEstado(Estatus.pendienteAsesor),
          'Un ingeniero de iFix la está revisando');
      expect(fraseEstado(Estatus.aceptada),
          'Aceptada · faltan tus datos de ingreso');
      expect(fraseEstado(Estatus.confirmada),
          'Confirmada · te contactaremos para agendar');
      expect(fraseEstado(Estatus.cancelada), 'Cancelada');
    });

    test('título en lenguaje natural', () {
      expect(tituloNatural(cotizacion('1')), 'Preventivo de tomografía');
      expect(
        tituloNatural(cotizacion('1',
            servicio: 'correctivo',
            modalidad: 'rayos_x',
            modalidadLabel: 'Rayos X')),
        'Correctivo de rayos X',
      );
      expect(
        tituloNatural(cotizacion('1',
            servicio: 'diagnostico',
            modalidad: 'otro',
            modalidadLabel: 'Otro')),
        'Diagnóstico de otro equipo',
      );
    });

    test('fecha relativa', () {
      final ahora = DateTime(2027, 1, 1, 0, 5);
      expect(fechaRelativa(DateTime(2027, 1, 1), ahora: ahora), 'Hoy');
      expect(
          fechaRelativa(DateTime(2026, 12, 31, 23, 59), ahora: ahora), 'Ayer');
      expect(
          fechaRelativa(DateTime(2026, 12, 18), ahora: ahora), '18 dic 2026');
      expect(
          fechaRelativa(DateTime(2026, 12, 18),
              ahora: DateTime(2026, 12, 25)),
          '18 dic');
    });

    test('precio sin decimales, y con decimales para el desglose', () {
      expect(formatoPrecio(18676), r'$18,676 MXN');
      expect(formatoPrecio(18676.5), r'$18,677 MXN');
      expect(formatoPrecio(18676, decimales: true), r'$18,676.00 MXN');
      expect(formatoPrecio(18676.5, decimales: true), r'$18,676.50 MXN');
      expect(formatoPrecio(0), r'$0 MXN');
      expect(formatoPrecio(1250000, decimales: true), r'$1,250,000.00 MXN');
    });
  });

  test('"Otro" deja de ser manual cuando el asesor le pone precio', () {
    Cotizacion otro(String status, double total) =>
        cotizacion('1', modalidad: 'otro', status: status, total: total);
    expect(otro(Estatus.pendienteAsesor, 0).esManual, isTrue);
    expect(otro(Estatus.cancelada, 0).esManual, isTrue);
    expect(otro(Estatus.generada, 14036).esManual, isFalse);
    expect(otro(Estatus.aceptada, 14036).esManual, isFalse);
  });

  group('Tarjeta', () {
    testWidgets('en revisión dice "Precio en camino"', (t) async {
      await abrir(
          t, [cotizacion('1', status: Estatus.pendienteAsesor, total: 0)]);
      expect(find.text('Precio en camino'), findsOneWidget);
      expect(find.textContaining('MXN'), findsNothing);
    });

    testWidgets('muestra equipo y precio, y abre el detalle', (t) async {
      Cotizacion? abierta;
      await abrir(t, [cotizacion('1')], onAbrir: (c) => abierta = c);
      expect(t.takeException(), isNull);
      expect(find.text('Siemens · Somatom go.Up'), findsOneWidget);
      expect(find.text(r'$18,676 MXN'), findsOneWidget);
      expect(find.text('Hoy'), findsOneWidget);
      await t.tap(find.byType(TarjetaCotizacion));
      expect(abierta?.id, '1');
    });
  });

  group('Buscador y estado vacío', () {
    testWidgets('el buscador aparece con más de 5', (t) async {
      final seis = [for (var i = 1; i <= 6; i++) cotizacion('$i')];
      await abrir(t, seis.take(5).toList());
      expect(find.byType(TextField), findsNothing);
      await abrir(t, seis);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('buscar también encuentra canceladas', (t) async {
      await abrir(t, [
        for (var i = 1; i <= 5; i++) cotizacion('$i'),
        cotizacion('99', status: Estatus.cancelada),
      ]);
      await t.enterText(find.byType(TextField), 'folio-99');
      await t.pumpAndSettle();
      expect(find.text('Folio FOLIO-99'), findsOneWidget);
      expect(find.byType(TarjetaCotizacion), findsOneWidget);

      await t.enterText(find.byType(TextField), 'nada');
      await t.pumpAndSettle();
      expect(find.textContaining('No encontramos'), findsOneWidget);
    });

    testWidgets('sin cotizaciones invita a pedir una', (t) async {
      var pidio = false;
      await abrir(t, [], onPedir: () => pidio = true);
      expect(find.text('Aún no tienes cotizaciones'), findsOneWidget);
      await t.tap(find.text('Pedir una cotización'));
      expect(pidio, isTrue);
    });
  });
}
