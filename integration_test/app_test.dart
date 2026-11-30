import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:modistapp/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Prueba de integración: carga inicial y formulario de acceso', (WidgetTester tester) async {
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 2));

    final camposTexto = find.byType(TextFormField);
    expect(camposTexto, findsAtLeastNWidgets(2));

    await tester.enterText(camposTexto.at(0), 'sebasmaestre08@gmail.com');
    await tester.enterText(camposTexto.at(1), '12345678');
    await tester.pumpAndSettle();
    
    expect(find.text('sebasmaestre08@gmail.com'), findsOneWidget);
  });
}