import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/core/formatos.dart';
import 'package:modistapp/models/conversacion.dart';

void main() {
  test('hora en formato de 12 horas', () {
    expect(hora12(DateTime(2026, 10, 29, 0, 8)), '12:08 a. m.');
    expect(hora12(DateTime(2026, 10, 29, 9, 5)), '9:05 a. m.');
    expect(hora12(DateTime(2026, 10, 29, 12, 30)), '12:30 p. m.');
    expect(hora12(DateTime(2026, 10, 29, 18, 0)), '6:00 p. m.');
  });

  test('hora de la lista y separadores de día', () {
    final ahora = DateTime(2026, 10, 29, 15);
    expect(horaLista(DateTime(2026, 10, 29, 9, 5), ahora), '9:05 a. m.');
    expect(horaLista(DateTime(2026, 10, 28, 9), ahora), 'Ayer');
    expect(diaConversacion(DateTime(2026, 10, 29, 1), ahora), 'Hoy');
    expect(diaConversacion(DateTime(2026, 10, 28, 1), ahora), 'Ayer');
    expect(diaConversacion(DateTime(2026, 10, 26, 1), ahora), 'Lunes 26 oct');
  });

  test('una foto sin descripción no muestra texto', () {
    Mensaje mensaje({String contenido = Mensaje.textoFoto, String? imagen}) => Mensaje.fromJson({
          'id': 'm1',
          'conversacion_id': 'c1',
          'de_taller': true,
          'contenido': contenido,
          'imagen_url': imagen,
          'created_at': '2026-10-29T10:00:00Z',
        });

    expect(mensaje(imagen: 'https://x/foto.jpg').texto, '');
    expect(mensaje(contenido: 'Así quedó', imagen: 'https://x/foto.jpg').texto, 'Así quedó');
    expect(mensaje(contenido: 'Hola').texto, 'Hola');
  });
}
