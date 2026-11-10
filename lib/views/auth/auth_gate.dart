import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/usuario.dart';
import '../../services/auth_service.dart';
import '../admin/admin_main_view.dart';
import '../client/client_main_view.dart';
import '../tailor/tailor_main_view.dart';
import 'login_view.dart';
import 'recuperar_contrasena_view.dart';
import 'register_view.dart'; 

const Color _primaryGreen = Color(0xFF1A4331);

/// Enrutador principal de la app basado en autenticación y roles de Supabase.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();
    final supabase = Supabase.instance.client;

    return StreamBuilder<AuthState>(
      stream: supabase.auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Color(0xFFF8FAFC),
            body: Center(child: CircularProgressIndicator(color: _primaryGreen)),
          );
        }

        final session = snapshot.data?.session;

        if (session == null) {
          return const LoginView();
        }

        // Entró con el enlace de "recuperar contraseña" del correo: primero
        // la contraseña nueva. Al guardarla llega userUpdated y sigue a su
        // inicio según su rol.
        if (snapshot.data?.event == AuthChangeEvent.passwordRecovery) {
          return NuevaContrasenaView(onListo: () {});
        }

        // 3. Si la sesión existe, verifica el perfil y el rol
        return FutureBuilder<Map<String, dynamic>?>(
          future: _checkUserProfileAndRole(session.user.id, authService),
          builder: (context, userSnapshot) {
            if (userSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                backgroundColor: Color(0xFFF8FAFC),
                body: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(color: _primaryGreen),
                      SizedBox(height: 16),
                      Text(
                        'Preparando todo a tu medida...',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            final data = userSnapshot.data;

            // Si hay error leyendo la BD, devolver al login por seguridad
            if (data == null) {
              return const LoginView();
            }


            // Usuario nuevo de Google 
            if (data['profile_exists'] == false) {
              return const RegisterView(); 
            }

            final membership = data['membership'];

            // Usuario sin taller asignado 
            if (membership == null) {
              return const ClientMainView();
            }

            // Usuario pertenece a un taller 
            final role = membership['role'] ?? 'client';
            final tallerId = membership['taller_id'] ?? '';

            if (role == 'admin') {
              return AdminMainView(tallerId: tallerId);
            }

            if (role == 'tailor' || role == 'receptionist') {
              return TailorMainView(
                tallerId: tallerId,
                rol: AppRole.fromString(role),
              );
            }

            return const ClientMainView();
          },
        );
      },
    );
  }

  Future<Map<String, dynamic>?> _checkUserProfileAndRole(String userId, AuthService authService) async {
    final supabase = Supabase.instance.client;
    try {
      final profile = await supabase
          .from('profiles')
          .select('id')
          .eq('id', userId)
          .maybeSingle();

      if (profile == null) {
        return {'profile_exists': false};
      }

      final membership = await authService.getUserStaffMembership(userId);
      return {
        'profile_exists': true,
        'membership': membership, 
      };
    } catch (e) {
      debugPrint("Error chequeando perfil: $e");
      return null;
    }
  }
}