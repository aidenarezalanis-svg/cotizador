import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ifix_cotizador/data/validacion_contrasena.dart';
import 'package:ifix_cotizador/data/validacion_correo.dart';
import 'package:ifix_cotizador/models/modelos.dart';
import 'package:ifix_cotizador/screens/auth_screen.dart';
import 'package:ifix_cotizador/theme.dart';

void main() {
  group('Correo', () {
    test('acepta formatos válidos, incluidos dominios de prueba', () {
      for (final c in [
        'ana@hospital.com',
        'ana.lopez+ifix@imss.gob.mx',
        'rosi@example.com',
        'admin@ifix.test',
        ' ana@gmail.com ',
      ]) {
        expect(validarCorreo(c), isNull, reason: c);
      }
    });

    test('rechaza formatos inválidos', () {
      for (final c in [
        null,
        '',
        'ana',
        'ana@',
        '@gmail.com',
        'ana@gmail',
        'ana@gmail.c',
        'ana lopez@gmail.com',
        'ana@gm ail.com',
        'ana@@gmail.com',
        'ana@a..com',
      ]) {
        expect(validarCorreo(c), isNotNull, reason: '$c');
      }
    });

    test('sugiere la corrección de cada error común', () {
      const casos = {
        'gmial.com': 'gmail.com',
        'gmai.com': 'gmail.com',
        'gamil.com': 'gmail.com',
        'hotmial.com': 'hotmail.com',
        'hotmal.com': 'hotmail.com',
        'outlok.com': 'outlook.com',
        'yaho.com': 'yahoo.com',
      };
      casos.forEach((malo, bueno) =>
          expect(sugerirCorreo('ana@$malo'), 'ana@$bueno'));
      expect(sugerirCorreo('Ana@GMIAL.com'), 'Ana@gmail.com');
    });

    test('no sugiere nada si está bien o incompleto', () {
      for (final c in [
        'ana@gmail.com',
        'ana@example.com',
        'gmial.com',
        '@gmial.com',
        '',
      ]) {
        expect(sugerirCorreo(c), isNull, reason: c);
      }
    });
  });

  test('reglas de contraseña', () {
    const casos = {
      'abcdefg1': true,
      'contraseña9': true,
      'ñññññññ1': true,
      'abc1': false,
      'abcdefgh': false,
      '12345678': false,
      '': false,
    };
    casos.forEach(
        (c, valida) => expect(esContrasenaValida(c), valida, reason: c));
  });

  test('errores de Firebase en español y sin códigos', () {
    expect(mensajeErrorAuth('email-already-in-use'),
        'Ya existe una cuenta con este correo');
    for (final c in ['wrong-password', 'user-not-found', 'invalid-credential']) {
      expect(mensajeErrorAuth(c), 'Correo o contraseña incorrectos');
    }
    expect(mensajeErrorAuth('too-many-requests'),
        'Hiciste muchos intentos; espera un momento y vuelve a probar');
    expect(mensajeErrorAuth('network-request-failed'),
        'Revisa tu conexión e inténtalo de nuevo');
    expect(mensajeErrorAuth('internal-error'), isNot(contains('internal')));
  });

  test('el perfil lee los datos de relleno como vacíos', () {
    final p = Perfil.fromMap(const {
      'displayName': 'Ana',
      'hospitalName': 'Mi hospital',
      'city': Perfil.sinDato,
    });
    expect(p.hospitalName, isEmpty);
    expect(p.city, isEmpty);
    expect(p.incompleto, isTrue);
  });

  group('Pantalla de acceso', () {
    Future<void> abrir(WidgetTester t, {bool registro = true}) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(360, 780);
      addTearDown(t.view.reset);
      await t.pumpWidget(
          MaterialApp(theme: buildTheme(), home: const AuthScreen()));
      if (registro) {
        await t.tap(find.text('Crear cuenta'));
        await t.pumpAndSettle();
      }
    }

    Finder campo(String etiqueta) =>
        find.widgetWithText(TextFormField, etiqueta);

    testWidgets('crear cuenta pide solo 3 campos', (t) async {
      await abrir(t);
      expect(t.takeException(), isNull);
      expect(find.byType(TextFormField), findsNWidgets(3));
      expect(find.text('Tu nombre'), findsNothing);
      final selector = t.widget<SegmentedButton<bool>>(
          find.byType(SegmentedButton<bool>));
      expect(selector.showSelectedIcon, isFalse);
    });

    testWidgets('la guía se palomea mientras se escribe', (t) async {
      await abrir(t);
      expect(find.byIcon(Icons.check), findsNothing);
      await t.enterText(campo('Contraseña'), 'abc');
      await t.pump();
      expect(find.byIcon(Icons.check), findsOneWidget);
      await t.enterText(campo('Contraseña'), 'abcdefg1');
      await t.pump();
      expect(find.byIcon(Icons.check), findsNWidgets(3));
    });

    testWidgets('avisa que no coinciden al salir, no al escribir', (t) async {
      await abrir(t);
      const aviso = 'Las contraseñas no coinciden';
      await t.enterText(campo('Contraseña'), 'abcdefg1');
      await t.enterText(campo('Confirmar contraseña'), 'abcdefg2');
      await t.pump();
      expect(find.text(aviso), findsNothing);

      await t.ensureVisible(campo('Correo'));
      await t.tap(campo('Correo'));
      await t.pumpAndSettle();
      expect(find.text(aviso), findsOneWidget);

      await t.enterText(campo('Confirmar contraseña'), 'abcdefg1');
      await t.pumpAndSettle();
      expect(find.text(aviso), findsNothing);
    });

    testWidgets('Enter avanza y el último campo envía', (t) async {
      await abrir(t);
      bool enFoco(String e) => t
          .widget<EditableText>(find.descendant(
              of: campo(e), matching: find.byType(EditableText)))
          .focusNode
          .hasFocus;
      await t.enterText(campo('Correo'), 'ana');
      await t.testTextInput.receiveAction(TextInputAction.next);
      await t.pump();
      expect(enFoco('Contraseña'), isTrue);
      await t.testTextInput.receiveAction(TextInputAction.next);
      await t.pump();
      expect(enFoco('Confirmar contraseña'), isTrue);

      // Intenta enviar: la validación lo detiene y explica qué falta.
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      expect(find.textContaining('Revisa tu correo'), findsOneWidget);
    });

    testWidgets('el botón aplica la corrección del correo', (t) async {
      await abrir(t);
      await t.enterText(campo('Correo'), 'ana@hotmal.com');
      await t.pump();
      expect(find.text('¿Quisiste decir ana@hotmail.com?'), findsOneWidget);
      await t.tap(find.text('Corregir'));
      await t.pump();
      expect(find.text('ana@hotmail.com'), findsOneWidget);
      expect(find.text('Corregir'), findsNothing);
    });

    testWidgets('iniciar sesión no pide las reglas nuevas', (t) async {
      await abrir(t, registro: false);
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.text('Mínimo 8 caracteres'), findsNothing);
      expect(find.text('Olvidé mi contraseña'), findsOneWidget);
    });
  });
}
