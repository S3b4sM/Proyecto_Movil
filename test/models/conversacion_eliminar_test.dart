import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/models/conversacion.dart';

void main() {
  final hoy = DateTime(2026, 11, 23, 12);

  Mensaje mensaje(String id, int horasAtras) => Mensaje(
        id: id,
        conversacionId: 'cv',
        deTaller: true,
        contenido: id,
        createdAt: hoy.subtract(Duration(hours: horasAtras)),
      );

  group('Conversación eliminada solo para mí', () {
    final conversacion = Conversacion(
      id: 'cv',
      tallerId: 't',
      clienteId: 'c',
      ultimoMensajeAt: hoy.subtract(const Duration(hours: 1)),
      createdAt: hoy.subtract(const Duration(days: 5)),
      borradoClienteAt: hoy.subtract(const Duration(hours: 2)),
    );

    test('el cliente solo ve los mensajes posteriores a eliminarla', () {
      expect(conversacion.muestraMensaje(mensaje('viejo', 3), soyTaller: false), isFalse);
      expect(conversacion.muestraMensaje(mensaje('nuevo', 1), soyTaller: false), isTrue);
    });

    test('el taller conserva todo el historial', () {
      expect(conversacion.muestraMensaje(mensaje('viejo', 3), soyTaller: true), isTrue);
      expect(conversacion.visiblePara(soyTaller: true), isTrue);
    });

    test('reaparece para el cliente porque llegó un mensaje nuevo', () {
      expect(conversacion.visiblePara(soyTaller: false), isTrue);
    });

    test('sin mensajes nuevos queda oculta solo para quien la eliminó', () {
      final sinNovedades = Conversacion(
        id: 'cv',
        tallerId: 't',
        clienteId: 'c',
        createdAt: hoy.subtract(const Duration(days: 5)),
        borradoTallerAt: hoy,
      );
      expect(sinNovedades.visiblePara(soyTaller: true), isFalse);
      expect(sinNovedades.visiblePara(soyTaller: false), isTrue);
    });

    test('lee las marcas desde Supabase', () {
      final c = Conversacion.fromJson({
        'id': 'cv',
        'taller_id': 't',
        'cliente_id': 'c',
        'created_at': '2026-11-20T10:00:00Z',
        'borrado_taller_at': '2026-11-22T10:00:00Z',
        'borrado_cliente_at': null,
      });
      expect(c.borradoTallerAt, DateTime.parse('2026-11-22T10:00:00Z').toLocal());
      expect(c.borradoClienteAt, isNull);
    });
  });
}
