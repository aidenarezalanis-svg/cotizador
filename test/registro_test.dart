import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ifix_cotizador/data/validacion_contrasena.dart';
import 'package:ifix_cotizador/data/validacion_correo.dart';
import 'package:ifix_cotizador/models/modelos.dart';
import 'package:ifix_cotizador/screens/auth_screen.dart';
import 'package:ifix_cotizador/services/firebase_service.dart';
import 'package:ifix_cotizador/services/mantener_sesion.dart';
import 'package:ifix_cotizador/theme.dart';
import 'package:ifix_cotizador/widgets/tarjeta_acceso.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Anota en qué orden se le llama.
class _Auth extends Fake implements FirebaseAuth {
  final pasos = <String>[];
  Object? falla;

  @override
  Future<void> setPersistence(Persistence persistence) async {
    if (falla != null) throw falla!;
    pasos.add('persistencia ${persistence.name}');
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword(
      {required String email, required String password}) async {
    final datos = await SharedPreferences.getInstance();
    pasos.add('entrar, guardada: ${datos.getBool(MantenerSesion.clave)}');
    throw FirebaseAuthException(code: 'invalid-credential');
  }

  @override
  Future<void> signOut() async => pasos.add('salir');
}

class _Servicio extends Fake implements FirebaseService {
  @override
  final _Auth auth = _Auth();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Mantener sesión', () {
    test('web: LOCAL si está marcada, SESSION si no', () async {
      final auth = _Auth();
      await MantenerSesion.aplicar(auth, true, web: true);
      expect(await MantenerSesion.leer(), isTrue);
      await MantenerSesion.aplicar(auth, false, web: true);
      expect(await MantenerSesion.leer(), isFalse);
      expect(auth.pasos, ['persistencia LOCAL', 'persistencia SESSION']);
    });

    test('si no puede evitar guardarla, no deja entrar', () async {
      final auth = _Auth()..falla = StateError('bloqueado');
      await MantenerSesion.aplicar(auth, true, web: true);
      await expectLater(
          MantenerSesion.aplicar(auth, false, web: true), throwsStateError);
    });

    test('al abrir, solo Android cierra y solo si se desmarcó', () async {
      final auth = _Auth();
      await MantenerSesion.cerrarSiNoSeMantiene(() => auth, web: false);
      expect(auth.pasos, isEmpty);

      SharedPreferences.setMockInitialValues({MantenerSesion.clave: false});
      await MantenerSesion.cerrarSiNoSeMantiene(() => auth, web: true);
      expect(auth.pasos, isEmpty);
      await MantenerSesion.cerrarSiNoSeMantiene(() => auth, web: false);
      expect(auth.pasos, ['salir']);
    });
  });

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

    Finder campo(String etiqueta) => find.descendant(
        of: find.byWidgetPredicate(
            (w) => w is CampoEtiquetado && w.etiqueta == etiqueta),
        matching: find.byType(TextFormField));

    testWidgets('tarjeta, etiquetas y textos de cada modo', (t) async {
      final semantica = t.ensureSemantics();
      await abrir(t, registro: false);
      expect(t.takeException(), isNull);
      expect(find.text('CORREO ELECTRÓNICO'), findsOneWidget);
      expect(find.text('CONTRASEÑA'), findsOneWidget);
      expect(find.text('INGRESAR'), findsOneWidget);
      expect(find.text('© 2026 iFix Medical Solutions'), findsOneWidget);
      expect(t.getSize(campo('Correo electrónico')).height, 56);
      expect(t.getSize(campo('Contraseña')).height, 56);
      // El lector de pantalla dice el nombre del campo, aun con texto escrito.
      await t.enterText(campo('Correo electrónico'), 'ana@hospital.com');
      await t.pump();
      for (final e in ['Correo electrónico', 'Contraseña']) {
        expect(
          t.getSemantics(find.descendant(
              of: campo(e), matching: find.byType(EditableText))),
          isSemantics(isTextField: true, label: e),
        );
      }

      await t.tap(find.text('Crear cuenta'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('CREAR CUENTA'), findsOneWidget);
      expect(find.text('CONFIRMAR CONTRASEÑA'), findsOneWidget);
      expect(find.text('Recibe tu cotización en minutos.'), findsOneWidget);
      expect(find.text('Mantener mi sesión iniciada'), findsNothing);
      semantica.dispose();
    });

    testWidgets('en pantalla ancha la tarjeta mide 440', (t) async {
      await abrir(t, registro: false);
      t.view.physicalSize = const Size(1400, 1000);
      await t.pump();
      final tarjeta = t.getRect(
          find.ancestor(of: find.byType(Form), matching: find.byType(Material))
              .first);
      expect(tarjeta.width, 440);
      expect(tarjeta.center.dx, 700);
      expect(t.getSize(campo('Contraseña')).height, 56);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('la casilla se guarda justo antes de entrar', (t) async {
      final anterior = FirebaseService.instance;
      final servicio = _Servicio();
      FirebaseService.instance = servicio;
      addTearDown(() => FirebaseService.instance = anterior);
      await abrir(t, registro: false);
      await t.pump();
      bool marcada() =>
          t.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value!;
      expect(marcada(), isTrue);

      await t.ensureVisible(find.byType(CheckboxListTile));
      await t.tap(find.byType(CheckboxListTile));
      await t.enterText(campo('Correo electrónico'), 'ana@hospital.com');
      await t.enterText(campo('Contraseña'), 'abcdefg1');
      await t.ensureVisible(find.text('INGRESAR'));
      await t.tap(find.text('INGRESAR'));
      await t.pumpAndSettle();
      // Fuera de web no se llama a setPersistence.
      expect(servicio.auth.pasos, ['entrar, guardada: false']);

      // Al volver al login recuerda la elección.
      await t.pumpWidget(const SizedBox());
      await abrir(t, registro: false);
      await t.pump();
      expect(marcada(), isFalse);
    });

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

      await t.ensureVisible(campo('Correo electrónico'));
      await t.tap(campo('Correo electrónico'));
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
      await t.enterText(campo('Correo electrónico'), 'ana');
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
      await t.enterText(campo('Correo electrónico'), 'ana@hotmal.com');
      await t.pump();
      expect(find.text('¿Quisiste decir ana@hotmail.com?'), findsOneWidget);
      await t.ensureVisible(find.text('Corregir'));
      await t.tap(find.text('Corregir'));
      await t.pump();
      expect(find.text('ana@hotmail.com'), findsOneWidget);
      expect(find.text('Corregir'), findsNothing);
    });

    testWidgets('iniciar sesión no pide las reglas nuevas', (t) async {
      await abrir(t, registro: false);
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.text('Mínimo 8 caracteres'), findsNothing);
      expect(find.text('¿Olvidaste tu contraseña?'), findsOneWidget);
    });
  });
}
