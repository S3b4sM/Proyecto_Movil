import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  User? get currentUser => _supabase.auth.currentUser;

  Session? get currentSession => _supabase.auth.currentSession;

  // escuchar cambios en el estado de autenticación
  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;

  // Inicia sesión con correo electrónico y contraseña
  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) async {
    return await _supabase.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  // Registro de usuario con rol de Cliente
  Future<AuthResponse> signUpClient({
    required String email,
    required String password,
    required String fullName,
    String? phone,
    String? city,
  }) async {
    final response = await _supabase.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': fullName.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
      },
    );

    return response;
  }

  // registro del deueño con rol de Administrador
  Future<AuthResponse> signUpTailor({
    required String email,
    required String password,
    required String fullName,
    required String tallerName,
    required String specialty,
    required String address,
    required String phone,
    int? yearsExperience,
  }) async {
    final response = await _supabase.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': fullName.trim(),
        'phone': phone.trim(),
        'city': address.trim(),
      },
    );

    final user = response.user;
    if (user == null) {
      throw const AuthException('No se pudo completar el registro del usuario.');
    }

    try {
      final tallerData = await _supabase
          .from('talleres')
          .insert({
            'owner_id': user.id,
            'name': tallerName.trim(),
            'specialty': specialty.trim(),
            'address': address.trim(),
            'phone': phone.trim(),
            'years_experience': yearsExperience ?? 0,
          })
          .select('id')
          .single();

      final String tallerId = tallerData['id'] as String;

      await _supabase.from('taller_members').insert({
        'taller_id': tallerId,
        'user_id': user.id,
        'role': 'admin',
      });
    } catch (e) {
      throw Exception('Usuario creado, pero hubo un error al registrar el taller: $e');
    }

    return response;
  }

  // cierra la sesión activa.
  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }

  static String getReadableErrorMessage(Object error) {
    if (error is AuthException) {
      final msg = error.message.toLowerCase();
      if (msg.contains('invalid login credentials') || msg.contains('invalid credentials')) {
        return 'Correo o contraseña incorrectos. Por favor verifica tus datos.';
      }
      if (msg.contains('user already registered') || msg.contains('already exists')) {
        return 'Ya existe una cuenta registrada con este correo electrónico.';
      }
      if (msg.contains('password should be at least')) {
        return 'La contraseña debe tener al menos 6 caracteres.';
      }
      if (msg.contains('email not confirmed')) {
        return 'Por favor confirma tu correo electrónico antes de ingresar.';
      }
      return error.message;
    }
    return error.toString().replaceAll('Exception: ', '');
  }
}
