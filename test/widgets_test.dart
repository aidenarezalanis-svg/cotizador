import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ifix_cotizador/data/catalogo.dart';
import 'package:ifix_cotizador/models/modelos.dart';
import 'package:ifix_cotizador/screens/cotizaciones_screen.dart';
import 'package:ifix_cotizador/screens/cuenta_screen.dart';
import 'package:ifix_cotizador/screens/formulario_screen.dart';
import 'package:ifix_cotizador/widgets/barra_pestanas.dart';
import 'package:ifix_cotizador/widgets/comunes.dart';

Cotizacion cotizacion({String status = Estatus.generada}) => Cotizacion(
      id: 'q1',
      ownerId: 'cliente1',
      folio: 'DXTCHT181226',
      serviceType: 'diagnostico',
      modalityId: 'tomografia',
      modalityLabel: 'Tomografía',
      equipmentName: 'Tomógrafo',
      brand: 'Siemens Healthineers',
      model: 'SOMATOM go.Top',
      problemDescription: 'Error E-402',
      photoUrls: const [],
      hospitalName: 'Hospital test',
      city: 'Cuernavaca',
      notificationEmail: 'cliente@hospital.mx',
      diagnosticConcept: 'Diagnóstico Tomografía (DX-TC-01)',
      diagnosticCode: 'DX-TC-01',
      diagnosticPrice: 8500,
      travelLabel: 'Viáticos Zona Centro',
      travelPrice: 2100,
      subtotal: 10600,
      iva: 1696,
      total: 12296,
      status: status,
      creada: DateTime(2026, 12, 18),
    );

const perfil = Perfil(
  uid: 'cliente1',
  email: 'cliente@hospital.mx',
  displayName: 'Vale',
  hospitalName: 'Hospital test',
  notificationEmail: 'cliente@hospital.mx',
  city: 'Cuernavaca',
);

Widget envolver(Widget w) => MaterialApp(home: Scaffold(body: w));

void main() {
  group('Estatus visible', () {
    testWidgets('cada estatus muestra un texto distinto', (t) async {
      final textos = <String>{};
      for (final e in [
        Estatus.generada,
        Estatus.pendienteAsesor,
        Estatus.aceptada,
        Estatus.confirmada,
        Estatus.cancelada,
      ]) {
        await t.pumpWidget(envolver(EstadoChip(e)));
        final texto = t.widget<Text>(find.byType(Text).first).data!;
        expect(texto, isNotEmpty);
        textos.add(texto);
      }
      expect(textos.length, 5, reason: 'cada estatus debe leerse diferente');
    });

    testWidgets('la línea de estado dice qué sigue', (t) async {
      await t.pumpWidget(
          envolver(LineaEstado(c: cotizacion(status: Estatus.pendienteAsesor))));
      expect(find.textContaining('precio'), findsWidgets);

      await t.pumpWidget(envolver(LineaEstado(c: cotizacion())));
      expect(find.textContaining('Tu cotización está lista'), findsOneWidget);

      await t.pumpWidget(
          envolver(LineaEstado(c: cotizacion(status: Estatus.confirmada))));
      expect(find.textContaining('Todo listo'), findsOneWidget);
    });
  });

  group('Asistente de solicitud', () {
    Widget asistente(String servicio) => MaterialApp(
          home: FormularioScreen(
            modalidad: modalidadPorId('tomografia'),
            perfil: perfil,
            seccion: seccionPorId(servicio),
          ),
        );

    testWidgets('empieza en el paso 1 con una sola pregunta', (t) async {
      await t.pumpWidget(asistente('diagnostico'));
      expect(find.text('Paso 1 de 5'), findsOneWidget);
      expect(find.textContaining('¿De qué marca es tu equipo'), findsOneWidget);
    });

    testWidgets('si falta la marca, avisa con una pista amable y no avanza',
        (t) async {
      await t.pumpWidget(asistente('diagnostico'));
      await t.tap(find.text('Continuar'));
      await t.pumpAndSettle();
      expect(find.textContaining('Elige la marca'), findsOneWidget);
      expect(find.text('Paso 1 de 5'), findsOneWidget);
    });

    testWidgets('preventivo no pide falla ni fotos (3 pasos)', (t) async {
      await t.pumpWidget(asistente('preventivo'));
      expect(find.text('Paso 1 de 3'), findsOneWidget);
    });

    testWidgets('el botón de ejemplo llena solo el paso visible', (t) async {
      await t.pumpWidget(asistente('diagnostico'));
      final ejemplo =
          find.byTooltip('Llenar este paso con datos de ejemplo');
      final falla =
          find.byWidgetPredicate((w) => w is TextField && w.maxLines == 4);
      String textoFalla() => t.widget<TextField>(falla).controller!.text;
      Future<void> tocar(Finder f) async {
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tocar(ejemplo);
      await tocar(find.text('Continuar'));

      // Paso 2: sigue vacío y no avanza hasta llenarlo.
      expect(textoFalla(), isEmpty);
      await tocar(find.text('Continuar'));
      expect(find.text('Paso 2 de 5'), findsOneWidget);
      await tocar(ejemplo);
      expect(textoFalla(), modalidadPorId('tomografia').defaultFalla);
      await tocar(find.text('Continuar'));

      // Paso 3: una foto por toque.
      expect(find.text('Paso 3 de 5'), findsOneWidget);
      expect(find.byType(FotoDataUrl), findsNothing);
      await tocar(ejemplo);
      expect(find.byType(FotoDataUrl), findsOneWidget);
      await tocar(find.text('Continuar'));

      // Paso 4: conserva los datos de la cuenta hasta tocar el botón.
      expect(find.text('Hospital test'), findsOneWidget);
      await tocar(ejemplo);
      expect(find.text('Hospital de Ejemplo'), findsOneWidget);
      await tocar(find.text('Sí, ahí está'));

      // Resumen: no hay nada que llenar.
      expect(find.text('¿Todo bien?'), findsOneWidget);
      expect(ejemplo, findsNothing);
    });
  });

  group('Saludo de inicio', () {
    test('salta el título y usa el primer nombre', () {
      const casos = {
        'Dra. Laura Méndez': 'Hola, Laura',
        'DR Juan Pérez': 'Hola, Juan',
        'ing. Ana': 'Hola, Ana',
        'Lic Sofía Ruiz': 'Hola, Sofía',
        'Mtro. Luis': 'Hola, Luis',
        'mtra Eva': 'Hola, Eva',
        '  Vale   Nares ': 'Hola, Vale',
        'Drake Solís': 'Hola, Drake',
        'Ingrid Mora': 'Hola, Ingrid',
        'Dra.': 'Hola',
        '': 'Hola',
      };
      casos.forEach((nombre, saludo) => expect(saludoPara(nombre), saludo));
    });

    testWidgets('el chip del hospital mide máximo 40 % y se puede tocar',
        (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(360, 740);
      addTearDown(t.view.reset);
      var toques = 0;
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          appBar: AppBar(title: const LogoIfix(size: 34), actions: [
            ChipHospital(
              hospital: 'Hospital General Dr. José G. Parres de Cuernavaca',
              onTap: () => toques++,
            ),
          ]),
        ),
      ));
      expect(t.takeException(), isNull);
      expect(t.getSize(find.byType(ChipHospital)).width,
          lessThanOrEqualTo(360 * 0.4));
      await t.tap(find.byType(ChipHospital));
      expect(toques, 1);
    });
  });

  group('Cuenta', () {
    Future<void> abrir(WidgetTester t) =>
        t.pumpWidget(const MaterialApp(home: CuentaScreen(perfil: perfil)));

    testWidgets('abre en modo lectura', (t) async {
      await abrir(t);
      expect(find.byType(TextFormField), findsNothing);
      expect(find.text('Correo para cotizaciones'), findsOneWidget);
      expect(find.text('Cuernavaca'), findsOneWidget);
      expect(find.text('Guardar cambios'), findsNothing);
      expect(find.text('Cerrar sesión'), findsOneWidget);
    });

    testWidgets('cancelar descarta lo escrito', (t) async {
      await abrir(t);
      await t.tap(find.text('Editar'));
      await t.pumpAndSettle();
      expect(find.byType(TextFormField), findsNWidgets(4));
      expect(find.text('Cerrar sesión').hitTestable(), findsOneWidget);

      await t.enterText(find.byType(TextFormField).last, 'Toluca');
      await t.ensureVisible(find.text('Cancelar'));
      await t.tap(find.text('Cancelar'));
      await t.pumpAndSettle();
      expect(find.text('Toluca'), findsNothing);
      expect(find.text('Cuernavaca'), findsOneWidget);

      await t.tap(find.text('Editar'));
      await t.pumpAndSettle();
      expect(find.text('Toluca'), findsNothing);
      expect(find.text('Cuernavaca'), findsOneWidget);
    });

    testWidgets('no guarda con un correo inválido y sugiere correcciones',
        (t) async {
      await abrir(t);
      await t.tap(find.text('Editar'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField).at(2), 'ana@hospital');
      await t.ensureVisible(find.text('Guardar cambios'));
      await t.tap(find.text('Guardar cambios'));
      await t.pumpAndSettle();
      expect(find.textContaining('Revisa tu correo'), findsOneWidget);
      expect(find.text('Guardar cambios'), findsOneWidget);

      await t.enterText(find.byType(TextFormField).at(2), 'ana@gmial.com');
      await t.pump();
      expect(find.text('¿Quisiste decir ana@gmail.com?'), findsOneWidget);
    });

    testWidgets('si faltan datos, "Completar" abre la edición', (t) async {
      expect(find.text('Completar'), findsNothing);
      await t.pumpWidget(MaterialApp(
        home: CuentaScreen(
          perfil: Perfil.fromMap(const {
            'uid': 'nuevo',
            'email': 'ana@example.com',
            'displayName': Perfil.sinDato,
            'hospitalName': Perfil.sinDato,
            'notificationEmail': 'ana@example.com',
            'city': Perfil.sinDato,
          }),
        ),
      ));
      expect(find.text(Perfil.sinDato), findsNothing);
      await t.tap(find.text('Completar'));
      await t.pumpAndSettle();
      expect(find.byType(TextFormField), findsNWidgets(4));
      expect(find.text('Completar'), findsNothing);
    });
  });

  group('Barra de pestañas', () {
    const nombres = ['Cotizaciones', 'Mis cotizaciones', 'Cuenta', 'Panel iFix'];

    Future<void> abrir(WidgetTester t, int cuantas,
        {bool sinAnimacion = false}) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(360, 740);
      addTearDown(t.view.reset);
      var activa = 0;
      await t.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: sinAnimacion),
          child: child!,
        ),
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            bottomNavigationBar: BarraPestanas(
              activa: activa,
              onCambiar: (i) => setState(() => activa = i),
              pestanas: [
                for (final n in nombres.take(cuantas))
                  PestanaBarra(
                      icono: Icons.circle_outlined,
                      iconoActivo: Icons.circle,
                      nombre: n),
              ],
            ),
          ),
        ),
      ));
    }

    Rect marco(WidgetTester t, int i) =>
        t.getRect(find.byType(AnimatedContainer).at(i));

    /// La cápsula completa, con su borde.
    Rect capsula(WidgetTester t) => t.getRect(find
        .descendant(
            of: find.byType(BarraPestanas), matching: find.byType(DecoratedBox))
        .first);

    /// Centrada en la pantalla, con 16 de margen o más, y las pestañas juntas
    /// (8 entre ellas) al centro de la cápsula.
    void centrada(WidgetTester t, int cuantas) {
      final barra = capsula(t);
      expect(barra.center.dx, closeTo(180, 0.01));
      expect(barra.width, inInclusiveRange(200, 360 - 32));
      for (var i = 1; i < cuantas; i++) {
        expect(marco(t, i).left - marco(t, i - 1).right, closeTo(8, 0.01));
      }
      expect((marco(t, 0).left + marco(t, cuantas - 1).right) / 2,
          closeTo(180, 0.01));
    }

    for (final cuantas in [2, 3, 4]) {
      testWidgets('con $cuantas pestañas sigue centrada al cambiar', (t) async {
        await abrir(t, cuantas);
        centrada(t, cuantas);
        for (final i in [cuantas - 1, 0, 1]) {
          await t.tap(find.text(nombres[i]).evaluate().isEmpty
              ? find.byTooltip(nombres[i])
              : find.text(nombres[i]));
          for (var cuadro = 0; cuadro < 8; cuadro++) {
            await t.pump(const Duration(milliseconds: 50));
            centrada(t, cuantas);
          }
          await t.pumpAndSettle();
        }
      });
    }

    testWidgets('la barra cambia de ancho poco a poco', (t) async {
      await abrir(t, 3);
      final inicio = capsula(t).width;
      await t.tap(find.byTooltip('Cuenta'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 175));
      final medio = capsula(t).width;
      await t.pumpAndSettle();
      expect(medio, inExclusiveRange(capsula(t).width, inicio));
    });

    for (final cuantas in [3, 4]) {
      testWidgets('caben $cuantas pestañas en 360 dp', (t) async {
        final semantica = t.ensureSemantics();
        await abrir(t, cuantas);
        for (var i = cuantas - 1; i >= 0; i--) {
          await t.tap(find.byTooltip(nombres[i]));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          for (var j = 0; j < cuantas; j++) {
            expect(marco(t, j).width, j == i ? greaterThan(48) : 48);
          }

          // Solo la activa muestra texto; las demás, tooltip.
          expect(find.text(nombres[i]), findsOneWidget);
          expect(find.byType(Tooltip), findsNWidgets(cuantas - 1));
          for (var j = 0; j < cuantas; j++) {
            final nodo = find.bySemanticsLabel(nombres[j]);
            expect(
                t.getSemantics(nodo),
                isSemantics(
                    label: nombres[j], isButton: true, isSelected: j == i));
            final area = t.getSize(nodo);
            expect(area.width, greaterThanOrEqualTo(48));
            expect(area.height, greaterThanOrEqualTo(48));
          }
        }
        semantica.dispose();
      });
    }

    testWidgets('una crece, la otra se encoge y la vecina se recorre',
        (t) async {
      await abrir(t, 3);
      final inicio = [for (var i = 0; i < 3; i++) marco(t, i)];
      await t.tap(find.byTooltip('Cuenta'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 175));
      final medio = [for (var i = 0; i < 3; i++) marco(t, i)];
      // A media animación conviven los dos nombres: uno sale y otro entra.
      expect(find.text('Cotizaciones'), findsOneWidget);
      expect(find.text('Cuenta'), findsOneWidget);
      await t.pumpAndSettle();
      final fin = [for (var i = 0; i < 3; i++) marco(t, i)];

      expect(medio[2].width, inExclusiveRange(inicio[2].width, fin[2].width));
      expect(medio[0].width, inExclusiveRange(fin[0].width, inicio[0].width));
      expect(medio[1].left, inExclusiveRange(fin[1].left, inicio[1].left));
      expect(find.text('Cotizaciones'), findsNothing);
    });

    testWidgets('tocar rápido varias pestañas no desborda la barra', (t) async {
      await abrir(t, 4);
      for (final i in [1, 3, 0, 2, 1]) {
        await t.tap(find.byTooltip(nombres[i]));
        for (var cuadro = 0; cuadro < 6; cuadro++) {
          await t.pump(const Duration(milliseconds: 20));
          expect(t.takeException(), isNull);
        }
      }
      await t.pumpAndSettle();
      expect(find.text('Mis cotizaciones'), findsOneWidget);
    });

    testWidgets('con reducir movimiento cambia sin animar', (t) async {
      await abrir(t, 3, sinAnimacion: true);
      await t.tap(find.byTooltip('Cuenta'));
      await t.pump();
      final enseguida = marco(t, 2);
      await t.pumpAndSettle();
      expect(marco(t, 2), enseguida);
      expect(enseguida.width, greaterThan(48));
      expect(marco(t, 0).width, 48);
    });
  });

  group('Foto ampliable', () {
    // PNG de 1x1 px.
    const foto = 'data:image/png;base64,'
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

    testWidgets('un toque abre la foto en grande y la X la cierra', (t) async {
      await t.pumpWidget(envolver(const FotoDataUrl(foto, ampliable: true)));
      expect(find.byType(FotoEnGrande), findsNothing);

      await t.tap(find.byType(FotoDataUrl));
      await t.pumpAndSettle();
      expect(find.byType(FotoEnGrande), findsOneWidget);

      await t.tap(find.byTooltip('Cerrar'));
      await t.pumpAndSettle();
      expect(find.byType(FotoEnGrande), findsNothing);
    });

    testWidgets('sin ampliable, tocar la foto no abre nada', (t) async {
      await t.pumpWidget(envolver(const FotoDataUrl(foto)));
      await t.tap(find.byType(FotoDataUrl));
      await t.pumpAndSettle();
      expect(find.byType(FotoEnGrande), findsNothing);
    });
  });
}
