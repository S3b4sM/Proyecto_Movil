import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/core/busqueda.dart';
import 'package:modistapp/core/periodo_pedidos.dart';
import 'package:modistapp/views/auth/recuperar_contrasena_view.dart';

void main() {
  group('Búsqueda por nombre', () {
    test('no importan tildes, mayúsculas ni espacios de más', () {
      expect(normalizarTexto('  José   PÉREZ '), 'jose perez');
      expect(coincideBusqueda('jose', ['José Pérez']), isTrue);
      expect(coincideBusqueda('PEREZ', ['José Pérez']), isTrue);
      expect(coincideBusqueda('nuñez', ['Ana Nunez']), isTrue);
    });

    test('cada palabra puede estar en cualquier campo', () {
      expect(coincideBusqueda('ana gom', ['Ana María Gómez']), isTrue);
      expect(coincideBusqueda('ana 300', ['Ana Gómez', null, '3001234567']), isTrue);
      expect(coincideBusqueda('ana luis', ['Ana Gómez']), isFalse);
    });

    test('una búsqueda vacía muestra todo', () {
      expect(coincideBusqueda('', ['lo que sea']), isTrue);
      expect(coincideBusqueda('   ', const []), isTrue);
    });
  });

  group('Periodo de los pedidos', () {
    final hoy = DateTime(2026, 11, 10, 15);

    test('por defecto son los últimos 2 meses e incluye los activos viejos', () {
      const periodo = PeriodoPedidos();
      expect(periodo.desde(hoy), DateTime(2026, 9, 10));
      expect(periodo.contiene(DateTime(2026, 10, 1), 'Entregado', hoy: hoy), isTrue);
      expect(periodo.contiene(DateTime(2026, 6, 1), 'Entregado', hoy: hoy), isFalse);
      expect(periodo.contiene(DateTime(2026, 6, 1), 'En proceso', hoy: hoy), isTrue);
    });

    test('este mes y últimos 7 días', () {
      expect(const PeriodoPedidos(TipoPeriodo.mes).desde(hoy), DateTime(2026, 11, 1));
      expect(const PeriodoPedidos(TipoPeriodo.semana).desde(hoy), DateTime(2026, 11, 4));
      expect(const PeriodoPedidos(TipoPeriodo.todo).desde(hoy), isNull);
      // Fuera de "2 meses", los activos viejos no se cuelan
      expect(
        const PeriodoPedidos(TipoPeriodo.mes).contiene(DateTime(2026, 6, 1), 'Pendiente', hoy: hoy),
        isFalse,
      );
    });

    test('un rango incluye el último día completo', () {
      final periodo = PeriodoPedidos.rango(DateTimeRange(start: DateTime(2026, 3, 1), end: DateTime(2026, 3, 31)));
      expect(periodo.contiene(DateTime(2026, 3, 31, 23, 59), 'Entregado', hoy: hoy), isTrue);
      expect(periodo.contiene(DateTime(2026, 4, 1), 'Entregado', hoy: hoy), isFalse);
      expect(periodo.contiene(DateTime(2026, 2, 28), 'Entregado', hoy: hoy), isFalse);
      expect(periodo.etiqueta(), '1/3/26 – 31/3/26');
    });
  });

  group('Recuperar contraseña', () {
    test('valida el formato del correo', () {
      expect(validarCorreo(''), 'El correo es obligatorio');
      expect(validarCorreo('ana@'), 'Por favor ingresa un correo válido');
      expect(validarCorreo('ana@correo'), 'Por favor ingresa un correo válido');
      expect(validarCorreo(' ana@correo.com '), isNull);
    });

    testWidgets('Enter en el correo intenta enviar el código y valida', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: RecuperarContrasenaView()));
      expect(find.text('¿Olvidaste tu contraseña?'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'no-es-correo');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      expect(find.text('Por favor ingresa un correo válido'), findsOneWidget);
    });
  });
}
