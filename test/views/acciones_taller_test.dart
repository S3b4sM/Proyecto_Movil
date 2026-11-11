import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/views/client/taller/perfil_taller_view.dart';

void main() {
  testWidgets('el perfil del taller termina con solicitar pedido y escribir al taller', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: AccionesTaller(tallerId: 't1', nombre: 'Sastrería Lola'),
        ),
      ),
    ));
    expect(find.text('¿Listo para tu prenda?'), findsOneWidget);
    expect(find.textContaining('Sastrería Lola'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Solicitar pedido'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Escribir al taller'), findsOneWidget);
  });
}
