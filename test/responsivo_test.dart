import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ifix_cotizador/data/catalogo.dart';
import 'package:ifix_cotizador/models/modelos.dart';
import 'package:ifix_cotizador/screens/cotizaciones_screen.dart';
import 'package:ifix_cotizador/screens/cuenta_screen.dart';
import 'package:ifix_cotizador/screens/detalle_screen.dart';
import 'package:ifix_cotizador/screens/exito_screen.dart';
import 'package:ifix_cotizador/screens/folios_screen.dart';
import 'package:ifix_cotizador/screens/formulario_screen.dart';
import 'package:ifix_cotizador/screens/ingreso_screen.dart';
import 'package:ifix_cotizador/screens/modalidad_screen.dart';
import 'package:ifix_cotizador/screens/panel_detalle_screen.dart';
import 'package:ifix_cotizador/screens/panel_screen.dart';
import 'package:ifix_cotizador/services/firebase_service.dart';
import 'package:ifix_cotizador/theme.dart';
import 'package:ifix_cotizador/widgets/comunes.dart';
import 'package:ifix_cotizador/widgets/contenido_responsivo.dart';
import 'package:ifix_cotizador/widgets/lista_cotizaciones.dart';

import 'panel_test.dart' as datos;
import 'panel_test.dart' show cotizacion;

class _Servicio extends Fake implements FirebaseService {
  _Servicio([this.status = Estatus.generada]);
  final String status;

  Cotizacion get _una => datos.cotizacion('1',
      status: status, contacto: 'Ana Ruiz', telefono: '7771234567');

  @override
  Stream<List<Cotizacion>> misCotizaciones(String uid) => Stream.value([_una]);
  @override
  Stream<List<Cotizacion>> todasLasCotizaciones() => Stream.value([_una]);
  @override
  Stream<List<Cotizacion>> pendientesDeAsesor() =>
      Stream.value([if (status == Estatus.pendienteAsesor) _una]);
  @override
  Stream<Cotizacion?> cotizacion(String id) => Stream.value(_una);
  @override
  Future<Cotizacion?> obtenerCotizacion(String id) async => _una;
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
      {double letra = 1, String status = Estatus.generada}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = pantalla;
    addTearDown(t.view.reset);
    FirebaseService.instance = _Servicio(status);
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
    (600.0, 2, 552.0),
    (899.0, 2, 851.0),
    (900.0, 3, 836.0),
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
      expect(rejilla.width, ancho - 32);
      final lado = (rejilla.width - 12) / 2;
      expect(rejilla.height, closeTo(lado / 1.05 * 3 + 24, 0.1));
    });
  }

  testWidgets('con letra grande la tarjeta crece y no se desborda', (t) async {
    // A 2 columnas: la letra de prueba, más ancha, parte los títulos a 3.
    await abrir(t, const Size(899, 1400), inicio(), letra: 2);
    expect(servicios(t).first.height, greaterThan(170));
  });

  testWidgets('Mis cotizaciones no pasa de 900 ni Cuenta de 720', (t) async {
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
      expect(r.width, 720);
      expect(r.center.dx, 960);
    }
  });

  final modalidad = modalidades.first;
  final seccion = secciones.first;
  final pantallas = <String, (double, Widget Function())>{
    'inicio': (1100, inicio),
    'Mis cotizaciones': (
      900,
      () => FoliosScreen(perfil: _perfil, onPedir: () {})
    ),
    'Cuenta': (720, () => const CuentaScreen(perfil: _perfil)),
    'modalidad': (
      720,
      () => ModalidadScreen(perfil: _perfil, seccion: seccion)
    ),
    'formulario': (
      720,
      () => FormularioScreen(
          modalidad: modalidad, perfil: _perfil, seccion: seccion)
    ),
    'ingreso': (
      720,
      () => IngresoScreen(cotizacion: cotizacion('1'), perfil: _perfil)
    ),
    'éxito': (
      720,
      () => const ExitoScreen(
          cotizacionId: '1', perfil: _perfil, automatica: false)
    ),
    'detalle': (
      1100,
      () => const DetalleScreen(cotizacionId: '1', perfil: _perfil)
    ),
    'Panel': (
      1100,
      () => PanelScreen(
          perfil: _perfil, onVistaCliente: () {}, onVerCuenta: () {})
    ),
    'detalle del Panel': (
      1100,
      () => const PanelDetalleScreen(cotizacionId: '1', asesor: _perfil)
    ),
  };

  for (final MapEntry(key: nombre, value: (maximo, pagina))
      in pantallas.entries) {
    for (final ancho in [360.0, 768.0, 1440.0]) {
      for (final status in [Estatus.pendienteAsesor, Estatus.confirmada]) {
        testWidgets('$nombre a $ancho ($status): cabe y va alineada',
            (t) async {
          // La letra de prueba es casi el doble de ancha que la real.
          await abrir(t, Size(ancho, 900), pagina(), letra: .6, status: status);
          if (ancho != 1440) return;
          for (final c in find.byType(ContenidoResponsivo).evaluate()) {
            final r = t.getRect(find.byWidget(c.widget));
            final interior = t.getRect(find
                .descendant(
                    of: find.byWidget(c.widget), matching: find.byType(Padding))
                .first);
            expect(r.center.dx, 720);
            expect(interior.width, maximo + 64);
          }
        });
      }
    }
  }

  testWidgets('la flecha, el título y los botones van con el contenido',
      (t) async {
    await abrir(t, const Size(1440, 900), Builder(
      builder: (context) => TextButton(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) =>
                ModalidadScreen(perfil: _perfil, seccion: seccion))),
        child: const Text('abrir'),
      ),
    ), letra: .6);
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    final rejilla = t.getRect(find.byType(GridView));
    expect(rejilla.width, 720);
    expect(t.getRect(find.byType(BackButtonIcon)).left, rejilla.left);
    final boton = t.getRect(find.byType(FilledButton));
    expect((boton.left, boton.right), (rejilla.left, rejilla.right));
    expect(t.getRect(find.byType(AppBar)).width, 1440);
  });

  testWidgets('el logo y el chip del hospital van con el contenido',
      (t) async {
    await abrir(t, const Size(1440, 900), inicio());
    final rejilla = t.getRect(find.byType(GridView));
    expect(t.getRect(find.byType(LogoIfix)).left, rejilla.left);
    expect(t.getRect(find.byType(ChipHospital)).right, rejilla.right);
  });

  for (final (ancho, cuantas) in [(360.0, 2), (768.0, 2), (1440.0, 3)]) {
    testWidgets('modalidad a $ancho: $cuantas columnas', (t) async {
      await abrir(t, Size(ancho, 1400),
          ModalidadScreen(perfil: _perfil, seccion: seccion),
          letra: .6);
      final r = [
        for (final m in modalidades)
          t.getRect(find
              .ancestor(of: find.text(m.label), matching: find.byType(InkWell))
              .first),
      ];
      expect(columnas(r), cuantas);
      if (ancho >= 600) expect(r.first.height, closeTo(150, 4));
    });
  }

  testWidgets('detalle en escritorio: el total se queda a la vista',
      (t) async {
    await abrir(t, const Size(1440, 560),
        const DetalleScreen(cotizacionId: '1', perfil: _perfil),
        status: Estatus.confirmada);
    final total = find.text('Total');
    final linea = find.byType(LineaEstado);
    expect(t.getRect(total).left, greaterThan(t.getRect(linea).right));
    await t.drag(find.byType(SingleChildScrollView), const Offset(0, -3000));
    await t.pumpAndSettle();
    expect(t.getRect(linea).bottom, lessThan(0));
    expect(total.hitTestable(), findsOneWidget);
  });

  testWidgets('detalle en tablet: una sola columna', (t) async {
    await abrir(t, const Size(768, 1400),
        const DetalleScreen(cotizacionId: '1', perfil: _perfil));
    expect(t.getRect(find.text('Total')).top,
        greaterThan(t.getRect(find.byType(LineaEstado)).bottom));
  });

  testWidgets('en escritorio el precio y la fecha van junto al título',
      (t) async {
    await abrir(t, const Size(1440, 900),
        FoliosScreen(perfil: _perfil, onPedir: () {}));
    final titulo =
        t.getRect(find.text(tituloNatural(cotizacion('1'))));
    final precio = t.getRect(find.text(r'$14,036 MXN', findRichText: true));
    final tarjeta = t.getRect(find.byType(TarjetaCotizacion));
    expect(precio.top, closeTo(titulo.top, 2));
    expect(tarjeta.right - precio.right, lessThan(24));
  });

  testWidgets('"Aceptada" solo cuando el cliente ya aceptó', (t) async {
    for (final (status, paso) in [
      (Estatus.pendienteAsesor, 'Tu respuesta'),
      (Estatus.generada, 'Tu respuesta'),
      (Estatus.aceptada, 'Aceptada'),
      (Estatus.confirmada, 'Aceptada'),
    ]) {
      await abrir(t, const Size(360, 400),
          Scaffold(body: LineaEstado(c: cotizacion('1', status: status))));
      for (final texto in ['Tu respuesta', 'Aceptada']) {
        expect(find.text(texto), texto == paso ? findsOneWidget : findsNothing,
            reason: '$status: $texto');
      }
    }
  });
}
