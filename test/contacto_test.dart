import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ifix_cotizador/data/contacto.dart';
import 'package:ifix_cotizador/data/panel.dart';
import 'package:ifix_cotizador/models/modelos.dart';
import 'package:ifix_cotizador/screens/ingreso_screen.dart';
import 'package:ifix_cotizador/services/firebase_service.dart';

import 'panel_test.dart' show cotizacion;

class _Servicio extends Fake implements FirebaseService {
  (String, String)? guardado;

  @override
  Future<void> confirmarIngreso(
    String id, {
    required String hospital,
    required String contacto,
    required String telefono,
    required String ubicacion,
    required String lugarAtencion,
    required String instrucciones,
  }) async =>
      guardado = (contacto, telefono);
}

void main() {
  group('Contacto', () {
    test('en cotizaciones viejas separa el nombre del teléfono', () {
      for (final (texto, nombre, telefonos) in [
        ('Laura Méndez, +52 777 123 4567', 'Laura Méndez', ['+52 777 123 4567']),
        ('Laura 777 123 4567', 'Laura', ['777 123 4567']),
        ('Laura, tel. 777 123 4567', 'Laura', ['777 123 4567']),
        ('Laura · Tel. 777 123 4567', 'Laura', ['777 123 4567']),
        ('Laura Cel: 7771234567', 'Laura', ['7771234567']),
        ('Maricel 7771234567', 'Maricel', ['7771234567']),
        (
          'Ana (55) 1234-5678 / 5587654321',
          'Ana',
          ['(55) 1234-5678', '5587654321']
        ),
        ('777 123 4567', '', ['777 123 4567']),
        ('Laura (777 123 4567)', 'Laura', ['777 123 4567']),
        ('laura12345678@x.com', 'laura12345678@x.com', <String>[]),
        ('Laura, ext. 204', 'Laura, ext. 204', <String>[]),
        ('', '', <String>[]),
      ]) {
        final c = Contacto.deCotizacion(cotizacion('1', contacto: texto));
        expect(c.nombre, nombre, reason: texto);
        expect(c.telefonos, telefonos, reason: texto);
      }
      expect(Contacto.deCotizacion(cotizacion('1')).telefonos, isEmpty);
    });

    test('con texto después del teléfono no se pierde nada', () {
      const texto = 'Ana 777 123 4567 o Luis 555 987 6543';
      expect(Contacto.deTexto(texto).nombre, texto);
      expect(Contacto.deTexto(texto).telefonos, hasLength(2));
    });

    test('con telefonoContacto el nombre queda tal cual', () {
      for (final nombre in ['Laura 2024-2025', 'Juan Cel', 'Ana 7771234567']) {
        final c = Contacto.deCotizacion(
            cotizacion('1', contacto: nombre, telefono: '+524420000000'));
        expect(c.nombre, nombre);
        expect(c.telefonos, ['+52 442 000 0000']);
      }
    });

    test('se puede buscar por teléfono', () {
      final c = cotizacion('1', contacto: 'Laura', telefono: '4420001234');
      expect(coincideBusqueda(c, '442 000 1234'), isTrue);
      expect(coincideBusqueda(c, '4429'), isFalse);
    });
  });

  testWidgets('pide el teléfono, le da formato y lo guarda solo con dígitos',
      (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(400, 1400);
    addTearDown(t.view.reset);
    final servicio = _Servicio();
    FirebaseService.instance = servicio;
    await t.pumpWidget(MaterialApp(
      home: IngresoScreen(
        cotizacion: cotizacion('1'),
        perfil: const Perfil(
          uid: 'cliente1',
          email: 'a@b.mx',
          displayName: 'Laura Méndez',
          hospitalName: 'Hospital Ángeles',
          notificationEmail: 'a@b.mx',
          city: 'Cuernavaca',
        ),
      ),
    ));
    Finder campo(String etiqueta) =>
        find.widgetWithText(TextFormField, etiqueta);
    final error = find.text('Escribe un teléfono de 10 dígitos');
    final telefono = campo('Teléfono del contacto');

    // El error espera a que se deje el campo.
    await t.enterText(telefono, '442000');
    await t.pumpAndSettle();
    expect(find.text('442 000'), findsOneWidget);
    expect(error, findsNothing);
    await t.enterText(campo('Ubicación'), 'Calle 1');
    await t.pumpAndSettle();
    expect(error, findsOneWidget);

    await t.enterText(campo('Lugar de atención'), 'Sala 2');
    await t.enterText(campo('Instrucciones de ingreso'), 'Recepción');
    await t.tap(find.text('Confirmar servicio'));
    await t.pumpAndSettle();
    expect(servicio.guardado, isNull);

    await t.enterText(telefono, '+524420000000');
    await t.pumpAndSettle();
    expect(find.text('+52 442 000 0000'), findsOneWidget);
    await t.tap(find.text('Confirmar servicio'));
    await t.pumpAndSettle();
    expect(servicio.guardado, ('Laura Méndez', '+524420000000'));
  });
}
