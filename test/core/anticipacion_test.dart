import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/core/formatos.dart';
import 'package:modistapp/models/taller.dart';
import 'package:modistapp/shared/widgets/formulario_widgets.dart';

void main() {
  test('primera fecha de entrega según los días de anticipación', () {
    final hoy = DateTime(2026, 11, 28, 21, 30);
    expect(primeraFechaEntrega(0, hoy: hoy), DateTime(2026, 11, 28));
    expect(primeraFechaEntrega(5, hoy: hoy), DateTime(2026, 12, 3));
    expect(textoAnticipacion(0), 'Recibe pedidos para entrega desde hoy');
    expect(textoAnticipacion(1), 'Mínimo 1 día de anticipación');
    expect(textoAnticipacion(5), 'Mínimo 5 días de anticipación');
  });

  test('el taller lee sus días de anticipación (0 si no tiene la columna)', () {
    final base = {
      'id': 't1',
      'owner_id': 'u1',
      'name': 'Sastrería Lola',
      'created_at': '2026-11-01T10:00:00Z',
    };
    expect(Taller.fromJson(base).diasAnticipacion, 0);
    expect(Taller.fromJson({...base, 'dias_anticipacion': 5}).diasAnticipacion, 5);
  });

  testWidgets('el calendario no deja elegir los días de anticipación', (tester) async {
    DateTime? elegida;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => SelectorFecha(
            fecha: elegida,
            diasMinimos: 5,
            onCambio: (f) => setState(() => elegida = f),
          ),
        ),
      ),
    ));
    final minima = primeraFechaEntrega(5);
    expect(find.text('Mínimo 5 días de anticipación: desde el ${fechaCorta(minima)}'), findsOneWidget);

    await tester.tap(find.byType(SelectorFecha));
    await tester.pumpAndSettle();

    // Hoy y los días bloqueados no se pueden tocar; el primer día permitido sí
    bool habilitado(DateTime dia) {
      final boton = find.ancestor(
        of: find.text('${dia.day}'),
        matching: find.byWidgetPredicate((w) => w is InkResponse),
      );
      if (boton.evaluate().isEmpty) return false;
      return (tester.widget(boton.first) as InkResponse).onTap != null;
    }

    final hoy = DateTime.now();
    if (hoy.month == minima.month) {
      expect(habilitado(DateTime(hoy.year, hoy.month, hoy.day)), isFalse);
    }
    expect(habilitado(minima), isTrue);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(elegida, minima);
  });
}
