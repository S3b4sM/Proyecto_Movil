import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/taller_member.dart';

class AuthService {
  AuthService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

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

  // Registro del dueño con rol de Administrador y creación de su Taller.
  // El trigger handle_new_user de la base de datos crea el perfil, el
  // taller y la membresía 'admin' en una sola transacción a partir de
  // estos metadatos, así que no queda nada a medias si algo falla.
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
    return await _supabase.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': fullName.trim(),
        'phone': phone.trim(),
        'taller_name': tallerName.trim(),
        'specialty': specialty.trim(),
        'address': address.trim(),
        'years_experience': yearsExperience ?? 0,
      },
    );
  }

  /// Membresía del usuario actual en un taller, o null si es cliente
  /// (o no hay sesión). Si pertenece a varios talleres, la más antigua.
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

  /// Obtiene el rol principal de un usuario en un taller.
  /// Si pertenece como staff ('admin', 'sastre', 'tailor', 'receptionist') devuelve ese rol;
  /// si no tiene membresía de staff o ocurre un error, devuelve por defecto 'client'.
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

  /// Obtiene la información de membresía de staff (rol y taller_id) de un usuario.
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
