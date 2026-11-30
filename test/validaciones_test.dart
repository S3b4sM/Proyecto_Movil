import 'package:flutter_test/flutter_test.dart';

bool esCorreoValido(String correo) {
  return correo.contains('@') && correo.contains('.') && correo.trim().length >= 5;
}

bool esContrasenaValida(String password) {
  return password.trim().length >= 6;
}

bool esBusquedaDireccionValida(String query) {
  return query.trim().length >= 2;
}

bool estaEnRangoValledupar(double lat, double lng) {
  return (lat >= 10.40 && lat <= 10.55) && (lng >= -73.32 && lng <= -73.20);
}

void main() {
  group('Pruebas Unitarias - Modistapp', () {
    test('Valida formato de correo electrónico correctamente', () {
      expect(esCorreoValido('sebasmaestre08@gmail.com'), isTrue);
      expect(esCorreoValido('correo_sin_arroba.com'), isFalse);
      expect(esCorreoValido(''), isFalse);
    });

    test('Valida longitud mínima de contraseña (6 caracteres)', () {
      expect(esContrasenaValida('12345678'), isTrue);
      expect(esContrasenaValida('123'), isFalse);
    });

    test('Evita búsquedas de dirección con menos de 2 caracteres', () {
      expect(esBusquedaDireccionValida('Calle 12'), isTrue);
      expect(esBusquedaDireccionValida('a'), isFalse);
    });

    test('Verifica coordenadas dentro del perímetro urbano de Valledupar', () {
      expect(estaEnRangoValledupar(10.4855, -73.2435), isTrue);
      expect(estaEnRangoValledupar(4.7110, -74.0721), isFalse);
    });
  });
}