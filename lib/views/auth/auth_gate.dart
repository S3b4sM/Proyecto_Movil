import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/auth_service.dart';
import '../client/client_main_view.dart';
import '../tailor/tailor_main_view.dart';
import 'login_view.dart';

const Color _primaryGreen = Color(0xFF1A4331);

/// Enrutador principal de la app basado en autenticación y roles de Supabase.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();

    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        // Estado de carga del Stream
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: _primaryGreen),
            ),
          );
        }

        final session = snapshot.data?.session;

        // Si no hay sesión activa, retorna LoginView
        if (session == null) {
          return const LoginView();
        }

        // Si la sesión existe, consulta el rol del usuario en taller_members
        return FutureBuilder<String>(
          future: authService.getUserPrimaryRole(session.user.id),
          builder: (context, roleSnapshot) {
            // Estado de carga del Future
            if (roleSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                backgroundColor: Color(0xFFF8FAFC),
                body: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(color: _primaryGreen),
                      SizedBox(height: 16),
                      Text(
                        'Verificando permisos de Modistapp...',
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

            final role = roleSnapshot.data ?? 'client';

            // Resolución del rol
            if (role == 'admin' || role == 'sastre' || role == 'receptionist') {
              return const TailorMainView();
            }

            return const ClientMainView();
          },
        );
      },
    );
  }
}
