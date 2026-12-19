import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ifix_cotizador/arranque.dart';

void main() {
  /// Mientras el splash sigue puesto, Flutter no manda cuadros a la pantalla.
  bool splashPuesto(WidgetTester t) => !t.binding.sendFramesToEngine;

  Future<void> abrir(WidgetTester t, Future<void> Function() iniciar,
      {Widget child = const QuitarSplash(child: Text('Listo'))}) async {
    t.binding.resetFirstFrameSent();
    addTearDown(Splash.quitar);
    Splash.conservar(t.binding);
    await t.pumpWidget(
        MaterialApp(home: Arranque(iniciar: iniciar, child: child)));
  }

  testWidgets('el splash espera a la pantalla que sigue', (t) async {
    final firebase = Completer<void>();
    await abrir(t, () => firebase.future);
    await t.pump(const Duration(seconds: 2));
    expect(splashPuesto(t), isTrue);

    firebase.complete();
    await t.pump();
    await t.pump();
    expect(find.text('Listo'), findsOneWidget);
    expect(splashPuesto(t), isFalse);
  });

  testWidgets('si Firebase falla, quita el splash y deja reintentar',
      (t) async {
    var intentos = 0;
    await abrir(t, () async {
      if (++intentos == 1) throw Exception('network error');
    });
    await t.pump();
    expect(splashPuesto(t), isFalse);
    expect(find.textContaining('No pudimos iniciar la app'), findsOneWidget);
    expect(find.textContaining('no hay internet'), findsOneWidget);

    await t.tap(find.text('Reintentar'));
    await t.pump();
    await t.pump();
    expect(find.text('Listo'), findsOneWidget);
  });

  testWidgets('un error inmediato tampoco lo deja atorado', (t) async {
    await abrir(t, () => throw StateError('sin configurar'));
    await t.pump();
    expect(splashPuesto(t), isFalse);
    expect(find.text('Reintentar'), findsOneWidget);
  });

  testWidgets('si Firebase nunca responde, muestra el error', (t) async {
    await abrir(t, () => Completer<void>().future);
    await t.pump(Splash.limite);
    await t.pump();
    expect(splashPuesto(t), isFalse);
    expect(find.text('Reintentar'), findsOneWidget);
  });

  testWidgets('si lo que sigue tarda, el splash se quita solo', (t) async {
    await abrir(t, () async {}, child: const Text('Cargando'));
    await t.pump();
    expect(splashPuesto(t), isTrue);
    await t.pump(Splash.limite);
    expect(splashPuesto(t), isFalse);
  });
}
