import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ifix_cotizador/data/contacto.dart';
import 'package:ifix_cotizador/data/panel.dart';
import 'package:ifix_cotizador/data/precio.dart';
import 'package:ifix_cotizador/models/modelos.dart';
import 'package:ifix_cotizador/screens/home_shell.dart';
import 'package:ifix_cotizador/screens/modalidad_screen.dart';
import 'package:ifix_cotizador/screens/panel_detalle_screen.dart';
import 'package:ifix_cotizador/screens/panel_screen.dart';
import 'package:ifix_cotizador/services/firebase_service.dart';
import 'package:ifix_cotizador/theme.dart';
import 'package:ifix_cotizador/widgets/comunes.dart';
import 'package:ifix_cotizador/widgets/fila_desvanecida.dart';
import 'package:ifix_cotizador/widgets/lista_cotizaciones.dart';

Cotizacion cotizacion(
  String id, {
  String status = Estatus.generada,
  DateTime? creada,
  DateTime? actualizada,
  double total = 14036,
  String servicio = 'correctivo',
  String hospital = 'Hospital Ángeles',
  String? contacto,
  String? telefono,
}) =>
    Cotizacion(
      id: id,
      ownerId: 'cliente1',
      folio: 'MC-$id',
      serviceType: servicio,
      modalityId: 'resonancia',
      modalityLabel: 'Resonancia',
      equipmentName: 'Resonador',
      brand: 'Siemens',
      model: 'Aera',
      problemDescription: 'No enciende',
      photoUrls: const [],
      hospitalName: hospital,
      city: 'Cuernavaca',
      notificationEmail: 'compras@angeles.mx',
      diagnosticConcept: 'Correctivo de resonancia',
      diagnosticCode: 'MC-MR-01',
      diagnosticPrice: 10000,
      travelLabel: 'Viáticos',
      travelPrice: 2100,
      subtotal: 12100,
      iva: 1936,
      total: status == Estatus.pendienteAsesor ? 0 : total,
      status: status,
      creada: creada ?? DateTime.now(),
      actualizada: actualizada,
      ingresoContact: contacto,
      telefonoContacto: telefono,
    );

class _Servicio extends Fake implements FirebaseService {
  _Servicio({
    this.admin = false,
    this.cotizaciones = const [],
    this.pendientesViejas = const [],
    this.conteos,
  });
  final bool admin;
  final List<Cotizacion> cotizaciones;

  /// Pendientes que ya no caben en las 200 más recientes.
  final List<Cotizacion> pendientesViejas;

  /// Lo que responde count(); sin esto, pedirlo hace fallar la prueba.
  final Map<FiltroPanel, int>? conteos;

  @override
  Future<bool> esAdmin(String uid) async => admin;
  @override
  Future<void> asegurarPerfil(User user) async {}
  @override
  Stream<Perfil?> perfil(String uid) => Stream.value(const Perfil(
        uid: 'u1',
        email: 'rosi@example.com',
        displayName: 'Rosi',
        hospitalName: 'iFix',
        notificationEmail: 'rosi@example.com',
        city: 'Cuernavaca',
      ));
  @override
  Stream<List<Cotizacion>> misCotizaciones(String uid) =>
      Stream.value(const []);
  @override
  Stream<List<Cotizacion>> todasLasCotizaciones() {
    if (!admin) throw StateError('un cliente no debe pedir todas');
    return Stream.value(cotizaciones);
  }

  @override
  Stream<List<Cotizacion>> pendientesDeAsesor() => Stream.value([
        ...cotizaciones.where(FiltroPanel.porCotizar.incluye),
        ...pendientesViejas,
      ]);

  @override
  Future<Map<FiltroPanel, int>> contarCotizaciones() async => conteos!;

  @override
  Stream<Cotizacion?> cotizacion(String id) =>
      Stream.value(cotizaciones.firstWhere((c) => c.id == id));
}

class _Usuario extends Fake implements User {
  @override
  String get uid => 'u1';
}

void main() {
  final ahora = DateTime(2026, 12, 19, 12);

  group('Datos del Panel', () {
    test('conteos de cada filtro', () {
      final conteos = contarPorFiltro([
        cotizacion('1', status: Estatus.pendienteAsesor),
        cotizacion('2', status: Estatus.pendienteAsesor),
        cotizacion('3'),
        cotizacion('4', status: Estatus.aceptada),
        cotizacion('5', status: Estatus.confirmada),
        cotizacion('6', status: Estatus.cancelada),
      ]);
      expect(conteos, {
        FiltroPanel.porCotizar: 2,
        FiltroPanel.esperando: 1,
        FiltroPanel.confirmadas: 2,
        FiltroPanel.canceladas: 1,
        FiltroPanel.todas: 6,
      });
    });

    test('pendientes: la que más espera primero; las demás, al revés', () {
      DateTime dia(int d) => DateTime(2026, 12, d);
      final orden = ordenarParaAdmin([
        cotizacion('g10', creada: dia(10)),
        cotizacion('p15', creada: dia(15), status: Estatus.pendienteAsesor),
        cotizacion('g18', creada: dia(18)),
        cotizacion('p12', creada: dia(12), status: Estatus.pendienteAsesor),
      ]);
      expect(orden.map((c) => c.id), ['p12', 'p15', 'g18', 'g10']);
    });

    test('monto del mes: solo confirmadas este mes, por fecha de respuesta',
        () {
      final r = ResumenPanel.de([
        cotizacion('creada antes, aceptada este mes',
            status: Estatus.aceptada,
            total: 1000,
            creada: DateTime(2026, 11, 28),
            actualizada: DateTime(2026, 12, 2)),
        cotizacion('confirmada este mes',
            status: Estatus.confirmada,
            total: 500.4,
            creada: DateTime(2026, 12, 1),
            actualizada: DateTime(2026, 12, 1)),
        cotizacion('mes pasado',
            status: Estatus.confirmada,
            total: 9000,
            creada: DateTime(2026, 11, 1),
            actualizada: DateTime(2026, 11, 30, 23, 59)),
        cotizacion('mismo mes de otro año',
            status: Estatus.aceptada,
            total: 9000,
            creada: DateTime(2025, 12, 5),
            actualizada: DateTime(2025, 12, 5)),
        cotizacion('sin respuesta', total: 9000, creada: ahora),
        cotizacion('cancelada',
            status: Estatus.cancelada, total: 9000, creada: ahora),
      ], ahora: ahora);
      expect(r.confirmadasMes, 2);
      expect(r.montoMes, closeTo(1500.4, 0.001));
      expect(formatoPrecio(r.montoMes), r'$1,500 MXN');
      expect(r.esperando, 1);
      expect(r.masAntigua, isNull);
    });

    test('cuánto lleva esperando', () {
      String hace(Duration d) => haceCuanto(ahora.subtract(d), ahora: ahora);
      expect(hace(const Duration(seconds: 20)), 'hace un momento');
      expect(hace(const Duration(minutes: 59)), 'hace 59 min');
      expect(hace(const Duration(hours: 3)), 'hace 3 h');
      expect(hace(const Duration(hours: 30)), 'hace 1 día');
      expect(hace(const Duration(days: 2)), 'hace 2 días');
    });

    test('busca en todos los campos, sin acentos', () {
      final c = cotizacion('77', contacto: 'Óscar Ruiz');
      for (final q in [
        '',
        'mc-77',
        'angeles',
        'CUERNAVACA',
        'compras@',
        'siemens',
        'aera',
        'oscar',
        'siemens cuernavaca',
      ]) {
        expect(coincideBusqueda(c, q), isTrue, reason: q);
      }
      expect(coincideBusqueda(c, 'siemens toluca'), isFalse);
    });

    test('frases para el admin', () {
      expect(fraseEstadoAdmin(Estatus.pendienteAsesor), 'Necesita tu precio');
      expect(fraseEstadoAdmin(Estatus.generada), 'Esperando al cliente');
      expect(
          fraseEstadoAdmin(Estatus.aceptada), 'Confirmada · agendar visita');
      expect(fraseEstadoAdmin(Estatus.cancelada), 'Cancelada');
    });
  });

  Future<void> abrir(WidgetTester t, _Servicio servicio,
      {Size pantalla = const Size(360, 1600)}) async {
    final anterior = FirebaseService.instance;
    FirebaseService.instance = servicio;
    addTearDown(() => FirebaseService.instance = anterior);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = pantalla;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        theme: buildTheme(), home: HomeShell(user: _Usuario())));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  Future<void> tocar(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  final variadas = [
    cotizacion('nueva',
        status: Estatus.pendienteAsesor,
        creada: DateTime.now().subtract(const Duration(minutes: 10))),
    cotizacion('vieja',
        status: Estatus.pendienteAsesor,
        creada: DateTime.now().subtract(const Duration(hours: 3, minutes: 5))),
    cotizacion('cliente', hospital: 'Hospital Toluca'),
    cotizacion('mes', status: Estatus.aceptada, contacto: 'Laura Méndez'),
    cotizacion('antes',
        status: Estatus.confirmada,
        servicio: 'preventivo',
        creada: DateTime(2020),
        actualizada: DateTime(2020)),
  ];

  group('Inicio según el rol', () {
    testWidgets('un cliente no ve nada del Panel', (t) async {
      await abrir(t, _Servicio());
      expect(find.byType(PanelScreen), findsNothing);
      expect(find.byTooltip('Panel'), findsNothing);
      expect(find.text('Vista de cliente'), findsNothing);
      expect(find.text('Volver al panel'), findsNothing);
      expect(find.text('Cotizaciones'), findsOneWidget);
      expect(find.byTooltip('Mis cotizaciones'), findsOneWidget);
    });

    testWidgets('un admin entra al Panel y puede ver como cliente', (t) async {
      // Ancha: la letra de prueba no cabe en las tarjetas de modalidad a 360.
      await abrir(t, _Servicio(admin: true),
          pantalla: const Size(800, 1600));
      expect(find.byType(PanelScreen), findsOneWidget);
      expect(find.byTooltip('Cuenta'), findsOneWidget);
      expect(find.byTooltip('Mis cotizaciones'), findsNothing);

      // Logo a la izquierda, con el texto debajo.
      final logo = t.getRect(find.byType(LogoIfix));
      final texto = t.getRect(find.text('Panel de administración'));
      expect(find.text('Panel iFix'), findsNothing);
      expect(logo.height, 34);
      expect(logo.left, 24);
      expect(texto.left, 24);
      expect(texto.top, greaterThanOrEqualTo(logo.bottom));

      // El avatar lleva la inicial y guarda el menú.
      expect(find.text('Vista de cliente'), findsNothing);
      await tocar(t, find.text('R'));
      expect(find.text('Cerrar sesión').hitTestable(), findsOneWidget);
      await tocar(t, find.text('Mi cuenta'));
      expect(find.text('Datos del hospital').hitTestable(), findsOneWidget);
      await tocar(t, find.byTooltip('Panel'));

      await tocar(t, find.text('R'));
      await tocar(t, find.text('Vista de cliente'));
      expect(find.byType(PanelScreen), findsNothing);
      expect(find.byTooltip('Mis cotizaciones'), findsOneWidget);
      expect(find.text('Estás en vista de cliente'), findsOneWidget);
      expect(find.text('Panel de administración'), findsNothing);

      // La franja sigue ahí al abrir otra pantalla, y "atrás" la cierra.
      await tocar(t, find.text('Diagnóstico'));
      expect(find.byType(ModalidadScreen), findsOneWidget);
      expect(find.byTooltip('Mis cotizaciones'), findsNothing);
      expect(find.text('Estás en vista de cliente'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byTooltip('Mis cotizaciones'), findsOneWidget);

      await tocar(t, find.text('Volver al panel'));
      expect(find.byType(PanelScreen), findsOneWidget);
    });
  });

  group('Panel', () {
    Finder tarjeta(String id) => find.ancestor(
        of: find.text('MC-$id'), matching: find.byType(TarjetaCotizacion));

    testWidgets('abre en "Por cotizar" con la más antigua primero', (t) async {
      await abrir(t, _Servicio(admin: true, cotizaciones: variadas));
      expect(find.text('Hola, Rosi'), findsOneWidget);
      expect(find.text('La más antigua: hace 3 h'), findsOneWidget);
      for (final texto in [
        'Por cotizar (2)',
        'Esperando al cliente (1)',
        'Confirmadas (2)',
        'Canceladas (0)',
        'Todas (5)',
      ]) {
        expect(find.text(texto), findsOneWidget, reason: texto);
      }
      expect(find.byType(TarjetaCotizacion), findsNWidgets(2));
      expect(find.text('Necesita tu precio'), findsNWidgets(2));
      expect(find.text('Sin precio'), findsNWidgets(2));
      expect(t.getTopLeft(tarjeta('vieja')).dy,
          lessThan(t.getTopLeft(tarjeta('nueva')).dy));
      expect(t.takeException(), isNull);
    });

    testWidgets('sin pendientes dice "Todo al día"', (t) async {
      await abrir(
          t, _Servicio(admin: true, cotizaciones: [cotizacion('1')]));
      // En la tarjeta de arriba y en el estado vacío.
      expect(find.text('Todo al día'), findsNWidgets(2));
      expect(find.text('No hay correctivos esperando precio'), findsOneWidget);
      await tocar(t, find.text('Ver todas'));
      expect(tarjeta('1'), findsOneWidget);
      expect(find.text(r'$14,036 MXN'), findsOneWidget);
    });

    testWidgets('tocar "Confirmadas este mes" lista solo las del mes',
        (t) async {
      await abrir(t, _Servicio(admin: true, cotizaciones: variadas));
      await tocar(t, find.text('Confirmadas este mes'));
      expect(find.byType(TarjetaCotizacion), findsOneWidget);
      expect(tarjeta('mes'), findsOneWidget);
      expect(find.text('Hospital Ángeles · Laura Méndez'), findsOneWidget);

      await tocar(t, find.text('Ver de todos los meses'));
      expect(find.byType(TarjetaCotizacion), findsNWidgets(2));
    });

    testWidgets('la búsqueda actualiza los conteos y se puede borrar',
        (t) async {
      await abrir(t, _Servicio(admin: true, cotizaciones: variadas));
      await t.enterText(find.byType(TextField), 'toluca');
      await t.pumpAndSettle();
      expect(find.text('Por cotizar (0)'), findsOneWidget);
      expect(find.text('Sin resultados en "Por cotizar"'), findsOneWidget);
      await tocar(t, find.text('Esperando al cliente (1)'));
      expect(tarjeta('cliente'), findsOneWidget);

      await tocar(t, find.byTooltip('Borrar búsqueda'));
      expect(find.text('Todas (5)'), findsOneWidget);
    });

    testWidgets('"Más filtros" muestra cuántos hay y se limpia', (t) async {
      await abrir(t, _Servicio(admin: true, cotizaciones: variadas));
      await tocar(t, find.text('Más filtros'));
      await tocar(t, find.text('Preventivo'));
      await tocar(t, find.text('Listo'));
      expect(find.text('Más filtros (1)'), findsOneWidget);
      expect(find.text('Todas (1)'), findsOneWidget);

      await tocar(t, find.text('Más filtros (1)'));
      await tocar(t, find.text('Limpiar'));
      await tocar(t, find.text('Listo'));
      expect(find.text('Más filtros'), findsOneWidget);
      expect(find.text('Todas (5)'), findsOneWidget);
    });

    testWidgets('con más de 200 no se pierde una pendiente vieja', (t) async {
      await abrir(
        t,
        _Servicio(
          admin: true,
          cotizaciones: [for (var i = 0; i < 200; i++) cotizacion('$i')],
          pendientesViejas: [
            cotizacion('olvidada',
                status: Estatus.pendienteAsesor,
                creada: DateTime.now().subtract(const Duration(days: 40))),
          ],
          conteos: {
            FiltroPanel.esperando: 230,
            FiltroPanel.confirmadas: 50,
            FiltroPanel.canceladas: 9,
            FiltroPanel.todas: 290,
          },
        ),
      );
      expect(tarjeta('olvidada'), findsOneWidget);
      expect(find.text('La más antigua: hace 40 días'), findsOneWidget);
      for (final texto in [
        'Por cotizar (1)',
        'Esperando al cliente (230)',
        'Confirmadas (50)',
        'Canceladas (9)',
        'Todas (290)',
      ]) {
        expect(find.text(texto), findsOneWidget, reason: texto);
      }
    });

    testWidgets('los filtros se desvanecen donde hay más y se recorren solos',
        (t) async {
      // A 360 la letra de prueba hace un chip más ancho que la pantalla.
      await abrir(t, _Servicio(admin: true, cotizaciones: variadas),
          pantalla: const Size(600, 1600));
      final fila = find.byType(FilaDesvanecida);

      /// Intensidad del desvanecido (izquierda, derecha).
      (double?, double?) bordes() {
        final v = t
            .widgetList<TweenAnimationBuilder<double>>(find.descendant(
                of: fila,
                matching: find.byType(TweenAnimationBuilder<double>)))
            .take(2)
            .map((w) => w.tween.end)
            .toList();
        return (v[0], v[1]);
      }

      Rect chip(String texto) => t.getRect(
          find.ancestor(of: find.text(texto), matching: find.byType(ChoiceChip)));

      expect(find.descendant(of: fila, matching: find.byType(ShaderMask)),
          findsOneWidget);
      expect(bordes(), (0.0, 1.0));

      // Este chip se asoma por la derecha: al tocarlo se ve completo y libre
      // del desvanecido.
      final marco = t.getRect(fila);
      const segundo = 'Esperando al cliente (1)';
      expect(chip(segundo).right, greaterThan(marco.right));
      final alto = marco.top;
      await t.tapAt(Offset(chip(segundo).left + 20, chip(segundo).center.dy));
      await t.pumpAndSettle();
      expect(chip(segundo).right, lessThanOrEqualTo(marco.right - 31));
      expect(t.getRect(fila).top, alto);
      expect(bordes(), (1.0, 1.0));

      // Al final de la fila solo queda el de la izquierda.
      await t.drag(fila, const Offset(-3000, 0));
      await t.pumpAndSettle();
      expect(bordes(), (1.0, 0.0));
    });

    testWidgets('en web el Panel va centrado y no pasa de 1100', (t) async {
      await abrir(t, _Servicio(admin: true, cotizaciones: variadas),
          pantalla: const Size(1920, 1080));
      final r = t.getRect(find.byType(FilaDesvanecida));
      expect(r.width, 1100);
      expect(r.center.dx, 960);
    });

    testWidgets('en pantalla ancha las 4 tarjetas van en una fila', (t) async {
      await abrir(t, _Servicio(admin: true, cotizaciones: variadas),
          pantalla: const Size(1200, 900));
      expect(t.getTopLeft(find.text('Por cotizar')).dy,
          t.getTopLeft(find.text('Monto confirmado del mes')).dy);
    });

    testWidgets('el detalle pendiente deja el precio y el envío a la vista',
        (t) async {
      await abrir(t, _Servicio(admin: true, cotizaciones: variadas),
          pantalla: const Size(360, 640));
      // Tocar la tarjeta de arriba baja hasta la lista.
      await tocar(t, find.text('Por cotizar'));
      await tocar(t, tarjeta('vieja'));
      expect(t.takeException(), isNull);
      expect(find.byType(PanelDetalleScreen), findsOneWidget);
      for (final s in ['Equipo y falla', 'Hospital y contacto', 'Precio']) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
      expect(find.text('Enviar cotización').hitTestable(), findsOneWidget);
      await t.enterText(
          find.widgetWithText(TextFormField, 'Precio sin IVA'), '10000');
      await t.pump();
      expect(find.text(r'Total con viáticos e IVA: $14,036.00 MXN'),
          findsOneWidget);

      // Sin precio no se envía.
      await t.enterText(
          find.widgetWithText(TextFormField, 'Precio sin IVA'), '');
      await tocar(t, find.text('Enviar cotización'));
      expect(find.text('Escribe un monto mayor a 0'), findsOneWidget);
    });
  });

  group('Acciones del detalle', () {
    Future<void> abrirDetalle(WidgetTester t, Cotizacion c) async {
      await abrir(t, _Servicio(admin: true, cotizaciones: [c]));
      await tocar(t, find.textContaining('Todas ('));
      await tocar(t, find.byType(TarjetaCotizacion));
      expect(find.byType(PanelDetalleScreen), findsOneWidget);
      expect(t.takeException(), isNull);
    }

    void seVen(List<String> visibles) {
      for (final texto in [
        'Enviar cotización',
        'Ver PDF',
        'Reenviar correo al cliente',
        'Datos de ingreso',
        'Copiar folio',
        'Ver más de este hospital',
      ]) {
        expect(find.text(texto),
            visibles.contains(texto) ? findsOneWidget : findsNothing,
            reason: texto);
      }
    }

    const siempre = ['Copiar folio', 'Ver más de este hospital'];

    final casos = {
      'pendiente': (
        cotizacion('1', status: Estatus.pendienteAsesor),
        ['Enviar cotización']
      ),
      'generada': (
        cotizacion('1'),
        ['Ver PDF', 'Reenviar correo al cliente']
      ),
      'aceptada sin datos de ingreso': (
        cotizacion('1', status: Estatus.aceptada),
        ['Ver PDF']
      ),
      'confirmada con datos de ingreso': (
        cotizacion('1', status: Estatus.confirmada, contacto: 'Laura'),
        ['Ver PDF', 'Datos de ingreso']
      ),
      'cancelada con precio': (
        cotizacion('1', status: Estatus.cancelada),
        ['Ver PDF']
      ),
      'cancelada sin precio': (
        cotizacion('1', status: Estatus.cancelada, total: 0),
        <String>[]
      ),
    };
    casos.forEach((nombre, caso) {
      testWidgets(nombre, (t) async {
        await abrirDetalle(t, caso.$1);
        seVen([...caso.$2, ...siempre]);
      });
    });

    /// Responde a un canal de la plataforma y guarda lo que recibió.
    List<MethodCall> escuchar(WidgetTester t, MethodChannel canal,
        {Object? respuesta}) {
      final llamadas = <MethodCall>[];
      final mensajero = t.binding.defaultBinaryMessenger;
      mensajero.setMockMethodCallHandler(canal, (l) async {
        llamadas.add(l);
        return respuesta;
      });
      addTearDown(() => mensajero.setMockMethodCallHandler(canal, null));
      return llamadas;
    }

    testWidgets('el teléfono y el correo se pueden tocar', (t) async {
      final abiertos = escuchar(
          t, const MethodChannel('plugins.flutter.io/url_launcher'),
          respuesta: true);
      await abrirDetalle(
          t,
          cotizacion('1',
              status: Estatus.confirmada,
              contacto: 'Laura Méndez, +52 777 123 4567'));
      expect(find.text('Laura Méndez'), findsOneWidget);
      await tocar(t, find.text('+52 777 123 4567'));
      await tocar(t, find.text('compras@angeles.mx'));
      final enlaces = [
        for (final l in abiertos) (l.arguments as Map)['url'] as String,
      ];
      expect(enlaces.first, 'tel:+527771234567');
      expect(enlaces.last, startsWith('mailto:compras@angeles.mx?subject='));
    });

    testWidgets('telefonoContacto sale con formato y se puede tocar',
        (t) async {
      final abiertos = escuchar(
          t, const MethodChannel('plugins.flutter.io/url_launcher'),
          respuesta: true);
      await abrirDetalle(
          t,
          cotizacion('1',
              status: Estatus.confirmada,
              contacto: 'Laura',
              telefono: '+524420000000'));
      await tocar(t, find.text('+52 442 000 0000'));
      expect((abiertos.first.arguments as Map)['url'], 'tel:+524420000000');
    });

    testWidgets('sin teléfono no muestra nada', (t) async {
      await abrirDetalle(
          t, cotizacion('1', status: Estatus.confirmada, contacto: 'Laura'));
      expect(find.text('Laura'), findsOneWidget);
      expect(find.text('Teléfono'), findsNothing);
      expect(find.byIcon(Icons.phone_outlined), findsNothing);
    });

    testWidgets('copiar folio avisa', (t) async {
      final llamadas = escuchar(t, SystemChannels.platform);
      await abrirDetalle(t, cotizacion('1'));
      await tocar(t, find.text('Copiar folio'));
      expect(find.text('Folio copiado'), findsOneWidget);
      final copia = llamadas.lastWhere((l) => l.method == 'Clipboard.setData');
      expect((copia.arguments as Map)['text'], 'MC-1');
    });

    testWidgets('"Ver más de este hospital" filtra la lista', (t) async {
      await abrir(t, _Servicio(admin: true, cotizaciones: variadas));
      await tocar(t, find.text('Esperando al cliente (1)'));
      await tocar(t, find.byType(TarjetaCotizacion));
      await tocar(t, find.text('Ver más de este hospital'));
      expect(find.byType(PanelDetalleScreen), findsNothing);
      expect(find.text('Todas (1)'), findsOneWidget);
      expect(find.byType(TarjetaCotizacion), findsOneWidget);

      await tocar(t, find.byTooltip('Quitar hospital'));
      expect(find.text('Todas (5)'), findsOneWidget);
    });

    test('encuentra teléfonos en el contacto', () {
      expect(telefonosEn('Laura 777 123 4567'), ['777 123 4567']);
      expect(telefonosEn('Ana (55) 1234-5678 / 5587654321'),
          ['(55) 1234-5678', '5587654321']);
      expect(telefonosEn('Laura, ext. 204'), isEmpty);
    });
  });
}
