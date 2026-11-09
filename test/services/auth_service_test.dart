import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/services/auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  User usuario({required bool nuevo}) => User.fromJson({
    'id': '00000000-0000-4000-8000-000000000001',
    'app_metadata': {'provider': 'email'},
    'user_metadata': <String, dynamic>{},
    'aud': 'authenticated',
    'created_at': '2026-11-09T00:00:00Z',
    'identities': nuevo
        ? [
            {
              'id': '00000000-0000-4000-8000-000000000001',
              'identity_id': '00000000-0000-4000-8000-000000000002',
              'user_id': '00000000-0000-4000-8000-000000000001',
              'identity_data': {'email': 'prueba@example.invalid'},
              'provider': 'email',
              'created_at': '2026-11-09T00:00:00Z',
            },
          ]
        : [],
  })!;

  test('Un correo existente no se anuncia como cuenta nueva', () {
    expect(
      () => AuthService.validarNuevoRegistro(
        AuthResponse(user: usuario(nuevo: false)),
      ),
      throwsA(
        isA<AuthException>().having(
          (e) => e.code,
          'code',
          'user_already_exists',
        ),
      ),
    );
  });

  test('Un alta válida pendiente de confirmación puede continuar', () {
    expect(
      () => AuthService.validarNuevoRegistro(
        AuthResponse(user: usuario(nuevo: true)),
      ),
      returnsNormally,
    );
  });

  test('Una respuesta vacía no representa un registro exitoso', () {
    expect(
      () => AuthService.validarNuevoRegistro(AuthResponse()),
      throwsA(isA<AuthException>()),
    );
  });

  test('El correo duplicado informado por Auth tiene mensaje legible', () {
    expect(
      AuthService.getReadableErrorMessage(
        const AuthException('User already registered'),
      ),
      contains('Ya existe una cuenta'),
    );
  });
}
