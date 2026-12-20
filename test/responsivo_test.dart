import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ifix_cotizador/data/catalogo.dart';
import 'package:ifix_cotizador/models/modelos.dart';
import 'package:ifix_cotizador/screens/cotizaciones_screen.dart';
import 'package:ifix_cotizador/screens/cuenta_screen.dart';
import 'package:ifix_cotizador/services/firebase_service.dart';
import 'package:ifix_cotizador/theme.dart';
import 'package:ifix_cotizador/widgets/lista_cotizaciones.dart';

import 'panel_test.dart' show cotizacion;

class _Servicio extends Fake implements FirebaseService {
  @override
  Stream<List<Cotizacion>> misCotizaciones(String uid) =>
      Stream.value([cotizacion('1')]);
}

const _perfil = Perfil(
  uid: 'u1',
  email: 'a@b.mx',
  displayName: 'Laura',
  hospitalName: 'Hospital Ángeles',
  notificationEmail: 'a@b.mx',
  city: 'Cuernavaca',
);

void main() {
  Future<void> abrir(WidgetTester t, Size pantalla, Widget pagina,
      {double letra = 1}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = pantalla;
    addTearDown(t.view.reset);
    FirebaseService.instance = _Servicio();
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(letra)),
        child: child!,
      ),
      home: pagina,
    ));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  Widget inicio() => CotizacionesScreen(
      perfil: _perfil, onVerFolios: () {}, onVerCuenta: () {});

  /// Espacio de cada tarjeta de servicio en la cuadrícula.
  List<Rect> servicios(WidgetTester t) => [
        for (final s in secciones)
          t.getRect(find.ancestor(
              of: find.text(s.title), matching: find.byType(Card))),
      ];

  int columnas(List<Rect> r) => r.map((x) => x.left).toSet().length;

  for (final (ancho, cuantas, contenido) in [
    (600.0, 2, 568.0),
    (899.0, 2, 867.0),
    (900.0, 3, 868.0),
    (1920.0, 3, 1100.0),
  ]) {
    testWidgets('inicio a $ancho: $cuantas columnas', (t) async {
      await abrir(t, Size(ancho, 1080), inicio());
      final r = servicios(t);
      expect(columnas(r), cuantas);
      final rejilla = t.getRect(find.byType(GridView));
      expect(rejilla.width, contenido);
      expect(rejilla.center.dx, ancho / 2);
      final filas = secciones.length / cuantas;
      expect(rejilla.height, 170 * filas + 12 * (filas - 1));
      // Sin deslizar se ven todas.
      expect(r.last.bottom, lessThan(1080));
    });
  }

  for (final ancho in [412.0, 599.0]) {
    testWidgets('inicio a $ancho: como en celular', (t) async {
      await abrir(t, Size(ancho, 1400), inicio());
      expect(columnas(servicios(t)), 2);
      final rejilla = t.getRect(find.byType(GridView));
      expect(rejilla.width, ancho - 32 < 560 ? ancho - 32 : 560);
      final lado = (rejilla.width - 12) / 2;
      expect(rejilla.height, closeTo(lado / 1.05 * 3 + 24, 0.1));
    });
  }

  testWidgets('con letra grande la tarjeta crece y no se desborda', (t) async {
    // A 2 columnas: la letra de prueba, más ancha, parte los títulos a 3.
    await abrir(t, const Size(899, 1400), inicio(), letra: 2);
    expect(servicios(t).first.height, greaterThan(170));
  });

  testWidgets('Mis cotizaciones y Cuenta no pasan de 900', (t) async {
    await abrir(
        t,
        const Size(1920, 1080),
        Scaffold(
          body: ListaCotizaciones(
              cotizaciones: [cotizacion('1')], onPedir: () {}, onAbrir: (_) {}),
        ));
    final tarjeta = t.getRect(find.byType(TarjetaCotizacion));
    expect(tarjeta.width, 900);
    expect(tarjeta.center.dx, 960);

    await abrir(
        t, const Size(1920, 1080), const CuentaScreen(perfil: _perfil));
    for (final c in find.byType(Card).evaluate()) {
      final r = t.getRect(find.byWidget(c.widget));
      expect(r.width, 900);
      expect(r.center.dx, 960);
    }
  });
}
