import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/models/resena.dart';
import 'package:modistapp/shared/widgets/resenas_widgets.dart';

Resena _resena(int estrellas, {AutorResena autor = AutorResena.cliente}) => Resena(
      id: '$estrellas',
      pedidoId: 'p',
      tallerId: 't',
      clienteId: 'c',
      autor: autor,
      autorNombre: 'Ana G.',
      calificacion: estrellas,
      fecha: DateTime(2026, 11, 11),
    );

void main() {
  group('Reseñas', () {
    test('lee una fila de la base de datos', () {
      final r = Resena.fromJson({
        'id': 'r1',
        'pedido_id': 'p1',
        'taller_id': 't1',
        'cliente_id': 'c1',
        'autor': 'taller',
        'autor_nombre': 'Sastrería Don José',
        'calificacion': 5,
        'comentario': 'Pagó a tiempo',
        'etiquetas': ['Pagó a tiempo'],
        'created_at': '2026-11-11T15:00:00Z',
        'updated_at': '2026-11-12T15:00:00Z',
      });
      expect(r.autor, AutorResena.taller);
      expect(r.calificacion, 5);
      expect(r.etiquetas, ['Pagó a tiempo']);
      expect(r.fecha.day, anyOf(12, 11)); // updated_at en hora local
    });

    test('el resumen calcula promedio y cuántas hay de cada estrella', () {
      final resumen = ResumenCalificacion.de([_resena(5), _resena(4), _resena(4), _resena(2)]);
      expect(resumen.promedio, 3.8);
      expect(resumen.total, 4);
      expect(resumen.porEstrellas, [0, 1, 0, 2, 1]);
      expect(resumen.texto, '3,8');
      expect(ResumenCalificacion.de(const []).vacia, isTrue);
    });

    test('lee el resumen de la vista de talleres', () {
      final r = ResumenCalificacion.fromJson(
          {'promedio': 4.6, 'total': 5, 'cinco': 3, 'cuatro': 2, 'tres': 0, 'dos': 0, 'una': 0});
      expect(r.porEstrellas, [0, 0, 0, 2, 3]);
      expect(r.texto, '4,6');
    });
  });

  testWidgets('la hoja de calificar pide elegir estrellas antes de enviar', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => mostrarCalificar(context, pedidoId: 'p1', alTaller: true, nombre: 'Sastrería Lola'),
            child: const Text('abrir'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(find.text('¿Cómo te fue con Sastrería Lola?'), findsOneWidget);
    expect(find.text('Elige las estrellas'), findsOneWidget);
    expect(find.text('Excelentes acabados'), findsOneWidget);

    await tester.tap(find.byTooltip('4 estrellas'));
    await tester.pumpAndSettle();
    expect(find.text('Bueno'), findsOneWidget);
    expect(find.text('Enviar calificación'), findsOneWidget);
  });

  testWidgets('las estrellas muestran medias estrellas', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Estrellas(valor: 3.5)));
    expect(find.byIcon(Icons.star_rounded), findsNWidgets(3));
    expect(find.byIcon(Icons.star_half_rounded), findsOneWidget);
    expect(find.byIcon(Icons.star_outline_rounded), findsOneWidget);
  });
}
