import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  User? get currentUser => _supabase.auth.currentUser;

  Session? get currentSession => _supabase.auth.currentSession;

  // Escuchar cambios en el estado de autenticación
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

  // Registro del dueño/sastre con rol de Administrador y creación de su Taller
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
    AuthResponse response;
    User? user;

    try {
      response = await _supabase.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'full_name': fullName.trim(),
          'phone': phone.trim(),
          'city': address.trim(),
        },
      );
      user = response.user;
    } catch (authError) {
      // Si el usuario ya fue creado en un intento anterior donde falló el taller
      final errorStr = authError.toString().toLowerCase();
      if (errorStr.contains('already registered') || errorStr.contains('already exists')) {
        response = await signInWithEmail(email: email, password: password);
        user = response.user;
      } else {
        rethrow;
      }
    }

    // Aseguramos tener una sesión activa con el token JWT del usuario
    if (_supabase.auth.currentSession == null) {
      try {
        final loginRes = await signInWithEmail(email: email, password: password);
        if (loginRes.user != null) {
          user = loginRes.user;
        }
      } catch (_) {
        // Si Supabase requiere confirmación de correo antes de iniciar sesión
      }
    }

    final activeUser = user ?? _supabase.auth.currentUser;
    if (activeUser == null) {
      throw const AuthException('No se pudo autenticar el usuario.');
    }
    final String userId = activeUser.id;

    try {
      // 1. Insertar el taller vinculándolo al owner_id
      final tallerData = await _supabase
          .from('talleres')
          .insert({
            'owner_id': userId,
            'name': tallerName.trim(),
            'specialty': specialty.trim(),
            'address': address.trim(),
            'phone': phone.trim(),
            'years_experience': yearsExperience ?? 0,
          })
          .select('id')
          .single();

      final String tallerId = tallerData['id'] as String;

      // 2. Insertar en taller_members (con fallback para columna 'role' o 'rol')
      try {
        await _supabase.from('taller_members').insert({
          'taller_id': tallerId,
          'user_id': userId,
          'role': 'admin',
        });
      } catch (_) {
        await _supabase.from('taller_members').insert({
          'taller_id': tallerId,
          'user_id': userId,
          'rol': 'admin',
        });
      }
    } catch (e) {
      throw Exception('Usuario creado, pero hubo un error al registrar el taller: $e');
    }

    return response;
  }

  // Cierra la sesión activa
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
