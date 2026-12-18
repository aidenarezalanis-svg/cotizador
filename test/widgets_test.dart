import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ifix_cotizador/data/catalogo.dart';
import 'package:ifix_cotizador/models/modelos.dart';
import 'package:ifix_cotizador/screens/formulario_screen.dart';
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

    testWidgets('con datos de ejemplo avanza al siguiente paso', (t) async {
      await t.pumpWidget(asistente('diagnostico'));
      // Funciona con el ícono directo o con el menú de opciones.
      if (find.byTooltip('Más opciones').evaluate().isNotEmpty) {
        await t.tap(find.byTooltip('Más opciones'));
        await t.pumpAndSettle();
        await t.tap(find.text('Llenar con datos de ejemplo'));
      } else {
        await t.tap(find.byTooltip('Llenar con datos de ejemplo'));
      }
      await t.pumpAndSettle();
      await t.tap(find.text('Continuar'));
      await t.pumpAndSettle();
      expect(find.text('Paso 2 de 5'), findsOneWidget);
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
