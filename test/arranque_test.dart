import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ifix_cotizador/arranque.dart';
import 'package:ifix_cotizador/models/modelos.dart';
import 'package:ifix_cotizador/screens/auth_screen.dart';
import 'package:ifix_cotizador/screens/home_shell.dart';
import 'package:ifix_cotizador/services/firebase_service.dart';

class _Usuario extends Fake implements User {
  @override
  String get uid => 'u1';
}

/// Firestore sin internet: nunca contesta.
class _SinRespuesta extends Fake implements FirebaseService {
  @override
  Future<bool> esAdmin(String uid) async => false;
  @override
  Future<void> asegurarPerfil(User user) => Completer<void>().future;
  @override
  Stream<Perfil?> perfil(String uid) => const Stream.empty();
}

void main() {
  /// Mientras el splash sigue puesto, Flutter no manda cuadros a la pantalla.
  bool splashPuesto(WidgetTester t) => !t.binding.sendFramesToEngine;

  Future<void> nunca() => Completer<void>().future;
  final aviso = find.textContaining('No pudimos revisar tu sesión');

  Future<void> abrir(
    WidgetTester t, {
    required Future<void> Function() iniciar,
    required Stream<User?> Function() sesion,
  }) async {
    t.binding.resetFirstFrameSent();
    addTearDown(Splash.quitar);
    Splash.conservar(t.binding);
    await t.pumpWidget(MaterialApp(
      home: Arranque(
        iniciar: iniciar,
        sesion: sesion,
        login: (aviso, conectar) =>
            AuthScreen(aviso: aviso, conectar: conectar),
        dentro: (_) => const QuitarSplash(child: Text('Dentro')),
      ),
    ));
  }

  testWidgets('la sesión se consulta hasta que Firebase está listo', (t) async {
    final firebase = Completer<void>();
    final sesion = StreamController<User?>();
    var consultada = false;
    await abrir(t, iniciar: () => firebase.future, sesion: () {
      consultada = true;
      return sesion.stream;
    });
    await t.pump(const Duration(seconds: 2));
    expect(consultada, isFalse);

    firebase.complete();
    await t.pump();
    expect(consultada, isTrue);
    expect(splashPuesto(t), isTrue);

    sesion.add(_Usuario());
    await t.pump();
    await t.pump();
    expect(find.text('Dentro'), findsOneWidget);
    expect(splashPuesto(t), isFalse);

    // Cerrar sesión regresa al login, sin aviso.
    sesion.add(null);
    await t.pump();
    await t.pump();
    expect(find.byType(AuthScreen), findsOneWidget);
    expect(aviso, findsNothing);
  });

  testWidgets('si la sesión nunca responde, muestra el login', (t) async {
    final sesion = StreamController<User?>();
    await abrir(t, iniciar: () async {}, sesion: () => sesion.stream);
    await t.pump(const Duration(seconds: 9));
    expect(find.byType(AuthScreen), findsNothing);
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(find.byType(AuthScreen), findsOneWidget);
    expect(aviso, findsOneWidget);
    expect(splashPuesto(t), isFalse);

    // Si responde tarde, entra sola.
    sesion.add(_Usuario());
    await t.pump();
    await t.pump();
    expect(find.text('Dentro'), findsOneWidget);
  });

  testWidgets('si Firebase nunca responde, muestra el login', (t) async {
    await abrir(t, iniciar: nunca, sesion: () => throw StateError('antes'));
    await t.pump(limiteArranque);
    await t.pump();
    expect(aviso, findsOneWidget);
    expect(splashPuesto(t), isFalse);
  });

  testWidgets('si Firebase falla, el login lo reintenta al entrar', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(800, 1400);
    addTearDown(t.view.reset);
    var intentos = 0;
    await abrir(
      t,
      iniciar: () async {
        if (++intentos == 1) throw Exception('network error');
      },
      sesion: () => Stream.value(_Usuario()),
    );
    await t.pump();
    expect(aviso, findsOneWidget);
    expect(find.textContaining('no hay internet'), findsOneWidget);
    expect(splashPuesto(t), isFalse);

    await t.enterText(
        find.widgetWithText(TextFormField, 'Correo'), 'ana@hospital.com');
    await t.enterText(
        find.widgetWithText(TextFormField, 'Contraseña'), 'abcdefg1');
    await t.tap(find.text('Entrar'));
    await t.pump();
    await t.pump();
    expect(intentos, 2);
    expect(find.text('Dentro'), findsOneWidget);
  });

  testWidgets('un error de la sesión tampoco deja atorado', (t) async {
    await abrir(t,
        iniciar: () async {}, sesion: () => Stream.error(StateError('x')));
    await t.pump();
    await t.pump();
    expect(aviso, findsOneWidget);
    expect(splashPuesto(t), isFalse);
    await t.pump(limiteArranque);
  });

  testWidgets('si el perfil no carga, deja reintentar o salir', (t) async {
    final anterior = FirebaseService.instance;
    FirebaseService.instance = _SinRespuesta();
    addTearDown(() => FirebaseService.instance = anterior);
    await t.pumpWidget(MaterialApp(home: HomeShell(user: _Usuario())));
    await t.pump(limiteArranque);
    await t.pump();
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.text('Cerrar sesión'), findsOneWidget);
  });
}
