import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/core/catalogo_medidas.dart';
import 'package:modistapp/core/prendas.dart';
import 'package:modistapp/views/medidas/elegir_prenda_view.dart';

void main() {
  testWidgets('elige blusa, quita y agrega medidas y continúa', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    SeleccionPrenda? resultado;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async =>
                resultado = await elegirPrenda(context, genero: MeasuresCatalog.dama),
            child: const Text('abrir'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    // Paso 1: prendas de dama
    expect(find.text('¿Qué prenda te vas a hacer?'), findsOneWidget);
    for (final p in ['Blusa', 'Falda', 'Pantalón', 'Vestido']) {
      expect(find.text(p), findsOneWidget);
    }
    await tester.tap(find.text('Blusa'));
    await tester.pumpAndSettle();

    // Paso 2: sus 13 medidas; 9 con la cámara
    expect(find.text('Medidas para blusa'), findsOneWidget);
    expect(find.text('Medir 9 medidas con la cámara'), findsOneWidget);

    // Quita la manga 3/4 (es a mano: la cámara sigue con 9)
    final fila = find.ancestor(of: find.text('Manga 3/4'), matching: find.byType(Row)).first;
    await tester.tap(find.descendant(of: fila, matching: find.byTooltip('Quitar')));
    await tester.pumpAndSettle();
    expect(find.text('Manga 3/4'), findsNothing);

    // Agrega la cadera (con la cámara: pasan a ser 10)
    await tester.tap(find.text('Agregar otra medida'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Cadera'), 200,
        scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Cadera'));
    await tester.pumpAndSettle();
    expect(find.text('Medir 10 medidas con la cámara'), findsOneWidget);

    await tester.tap(find.text('Medir 10 medidas con la cámara'));
    await tester.pumpAndSettle();

    expect(resultado?.prenda?.id, 'blusa');
    expect(resultado!.claves, isNot(contains('largo_manga_3_4')));
    expect(resultado!.claves, contains('cadera'));
    expect(resultado!.aMano, ['escote', 'largo_blusa', 'largo_manga_corta']);
  });

  testWidgets('atrás desde las medidas vuelve a elegir la prenda', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ElegirPrendaView(genero: MeasuresCatalog.caballero)));
    await tester.tap(find.text('Camisa'));
    await tester.pumpAndSettle();
    expect(find.text('Medidas para camisa'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('¿Qué prenda te vas a hacer?'), findsOneWidget);
  });
}
