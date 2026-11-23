import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/core/catalogo_medidas.dart';
import 'package:modistapp/views/medidas/widgets/figura_medidas.dart';
import 'package:modistapp/views/medidas/widgets/panel_figura.dart';

void main() {
  testWidgets('cada medida de dama y caballero tiene su animación', (tester) async {
    for (final genero in [MeasuresCatalog.dama, MeasuresCatalog.caballero]) {
      for (final m in MeasuresCatalog.campos(genero)) {
        expect(AnimacionMedida.tiene(m.clave), isTrue, reason: m.clave);
        await tester.pumpWidget(MaterialApp(
          home: SizedBox(
            width: 360,
            height: 220,
            child: AnimacionMedida(key: ValueKey('$genero${m.clave}'), genero: genero, clave: m.clave),
          ),
        ));
        // Recorre el ciclo: cinta apareciendo, cerrándose y el visto
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 900));
        }
        expect(tester.takeException(), isNull, reason: m.clave);
      }
    }
  });

  testWidgets('la figura muestra la sección, la talla y abre la medida tocada', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final campos = {
      for (final m in MeasuresCatalog.campos(MeasuresCatalog.dama))
        m.clave: TextEditingController(text: switch (m.clave) {
          'busto' => '92',
          'cintura' => '74',
          'cadera' => '100',
          _ => '',
        }),
    };
    String? editada;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PanelFiguraMedidas(
            genero: MeasuresCatalog.dama,
            campos: campos,
            camara: const {'cintura'},
            pedidas: const ['busto'],
            onEditar: (c) => editada = c,
            onCamara: (_) {},
          ),
        ),
      ),
    ));

    expect(find.text('Talla sugerida'), findsOneWidget);
    expect(find.text('M'), findsOneWidget);
    expect(find.text('Te la pidió tu taller'), findsOneWidget);
    expect(find.text('92 cm'), findsOneWidget);

    await tester.tap(find.text('Busto'));
    expect(editada, 'busto');

    // Otra sección
    await tester.tap(find.textContaining('Brazos'));
    await tester.pump();
    expect(find.text('Largo de manga'), findsOneWidget);
  });

  testWidgets('la ficha muestra solo sus medidas y permite quitar y agregar', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final campos = {
      for (final m in MeasuresCatalog.campos(MeasuresCatalog.dama)) m.clave: TextEditingController(),
    };
    // Solo dos medidas de la sección Busto y torso: busto y cintura
    final busto = MeasuresCatalog.secciones(MeasuresCatalog.dama).first;
    final secciones = [
      SeccionMedidas(busto.titulo, busto.icono, [
        for (final m in busto.medidas)
          if (m.clave == 'busto' || m.clave == 'cintura') m,
      ]),
    ];
    String? quitada;
    var agregar = 0;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PanelFiguraMedidas(
            genero: MeasuresCatalog.dama,
            campos: campos,
            camara: const {},
            onEditar: (_) {},
            onCamara: (_) {},
            secciones: secciones,
            onQuitar: (c) => quitada = c,
            onAgregar: () => agregar++,
          ),
        ),
      ),
    ));

    expect(find.text('Busto y torso · 0/2'), findsOneWidget);
    expect(find.textContaining('Brazos'), findsNothing);
    expect(find.text('Ancho de hombros'), findsNothing);

    final filaBusto = find.ancestor(of: find.text('Busto'), matching: find.byType(Row)).first;
    await tester.tap(find.descendant(of: filaBusto, matching: find.byTooltip('Quitar de la ficha')));
    expect(quitada, 'busto');

    await tester.tap(find.text('Agregar otra medida'));
    expect(agregar, 1);
  });
}
