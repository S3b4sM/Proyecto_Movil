import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/taller_member.dart';

class AuthService {
  AuthService({SupabaseClient? client})
    : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  User? get currentUser => _supabase.auth.currentUser;

  Session? get currentSession => _supabase.auth.currentSession;

  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;

  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) async {
    return await _supabase.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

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

    validarNuevoRegistro(response);
    return response;
  }

  Future<AuthResponse> signUpTailor({
    required String email,
    required String password,
    required String fullName,
    required String tallerName,
    required String specialty,
    required String address,
    required String phone,
    int? yearsExperience,
    double? latitude,
    double? longitude,
  }) async {
    await validarNombreTaller(tallerName);
    final response = await _supabase.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': fullName.trim(),
        'phone': phone.trim(),
        'taller_name': tallerName.trim(),
        'specialty': specialty.trim(),
        'address': address.trim(),
        'years_experience': yearsExperience ?? 0,
        'latitude': ?latitude,
        'longitude': ?longitude,
      },
    );
    validarNuevoRegistro(response);
    return response;
  }

  /// Supabase puede simular un alta para un correo confirmado ya existente.
  /// Una respuesta sin identidades no representa una cuenta nueva.
  static void validarNuevoRegistro(AuthResponse response) {
    if (response.user == null) {
      throw const AuthException(
        'No se pudo crear la cuenta. Inténtalo nuevamente.',
      );
    }
    if (response.session == null &&
        response.user!.identities?.isEmpty == true) {
      throw const AuthException(
        'Ya existe una cuenta registrada con este correo electrónico.',
        code: 'user_already_exists',
      );
    }
  }

  Future<void> validarNombreTaller(String nombre) async {
    final disponible = await _supabase.rpc(
      'nombre_taller_disponible',
      params: {'p_nombre': nombre.trim()},
    );
    if (disponible != true) {
      throw const AuthException(
        'Ya existe un taller con este nombre. Elige otro.',
        code: 'taller_name_taken',
      );
    }
  }

  Future<TallerMember?> obtenerMembresia() async {
    final user = currentUser;
    if (user == null) return null;

    final data = await _supabase
        .from('taller_members')
        .select()
        .eq('user_id', user.id)
        .order('created_at', ascending: true)
        .limit(1)
        .maybeSingle();
    return data == null ? null : TallerMember.fromJson(data);
  }

  Future<String> getUserPrimaryRole(String userId) async {
    try {
      final response = await _supabase
          .from('taller_members')
          .select('role')
          .eq('user_id', userId)
          .inFilter('role', ['admin', 'tailor', 'receptionist'])
          .limit(1)
          .maybeSingle();

      if (response != null && response['role'] != null) {
        return response['role'] as String;
      }
      return 'client';
    } catch (_) {
      return 'client';
    }
  }

  Future<Map<String, String>?> getUserStaffMembership(String userId) async {
    try {
      final response = await _supabase
          .from('taller_members')
          .select('role, taller_id')
          .eq('user_id', userId)
          .inFilter('role', ['admin', 'tailor', 'receptionist'])
          .limit(1)
          .maybeSingle();

      if (response != null) {
        return {
          'role': response['role'] as String? ?? 'client',
          'taller_id': response['taller_id'] as String? ?? '',
        };
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }

  // ------------------------------------------------------------------
  // Recuperar contraseña (sirve igual para cliente, sastre y admin)
  // ------------------------------------------------------------------

  /// Envía al correo el código (y el enlace) para crear una contraseña
  /// nueva. En el celular el enlace vuelve a abrir la app.
  Future<void> enviarCodigoRecuperacion(String email, {bool web = false}) async {
    await _supabase.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: web ? null : 'io.supabase.modistapp://login-callback',
    );
  }

  /// Comprueba el código del correo; si es correcto deja la sesión
  /// iniciada para poder cambiar la contraseña.
  Future<void> verificarCodigoRecuperacion(String email, String codigo) async {
    await _supabase.auth.verifyOTP(
      email: email.trim(),
      token: codigo.trim(),
      type: OtpType.recovery,
    );
  }

  Future<void> cambiarContrasena(String nueva) async {
    await _supabase.auth.updateUser(UserAttributes(password: nueva));
  }

  static String getReadableErrorMessage(Object error) {
    if (error is AuthException) {
      final msg = error.message.toLowerCase();
      if (msg.contains('invalid login credentials') ||
          msg.contains('invalid credentials')) {
        return 'Correo o contraseña incorrectos. Por favor verifica tus datos.';
      }
      if (msg.contains('user already registered') ||
          msg.contains('already exists')) {
        return 'Ya existe una cuenta registrada con este correo electrónico.';
      }
      if (msg.contains('password should be at least')) {
        return 'La contraseña debe tener al menos 6 caracteres.';
      }
      if (msg.contains('email not confirmed')) {
        return 'Por favor confirma tu correo electrónico antes de ingresar.';
      }
      if (msg.contains('token has expired') ||
          (msg.contains('invalid') && msg.contains('otp')) ||
          error.code == 'otp_expired') {
        return 'El código no es válido o ya venció. Pide uno nuevo.';
      }
      if (msg.contains('should be different')) {
        return 'La nueva contraseña debe ser distinta de la anterior.';
      }
      // 429: límite de envío de correos del servidor de Supabase
      if (error.statusCode == '429' || msg.contains('rate limit')) {
        return 'Se alcanzó el límite de correos de verificación. '
            'Espera unos minutos e inténtalo de nuevo.';
      }
      return error.message;
    }
    return error.toString().replaceAll('Exception: ', '');
  }
}
