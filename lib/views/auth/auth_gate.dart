import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/usuario.dart';
import '../../services/auth_service.dart';
import '../admin/admin_main_view.dart';
import '../client/client_main_view.dart';
import '../recepcion/recepcion_main_view.dart';
import '../tailor/tailor_main_view.dart';
import 'login_view.dart';
import 'recuperar_contrasena_view.dart';
import 'register_view.dart';
import 'splash_view.dart';
import '../../core/app_colors.dart';
import '../../core/app_tema.dart';
import '../../shared/widgets/marca.dart';

/// Avisa a la pantalla de entrada que ya hay algo que mostrar.
Widget _listo(Widget pantalla) {
  WidgetsBinding.instance.addPostFrameCallback((_) => appLista.value = true);
  return pantalla;
}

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
          return const _Esperando();
        }

        final session = snapshot.data?.session;

        if (session == null) {
          return _listo(const LoginView());
        }

        // Entró con el enlace de "recuperar contraseña" del correo: primero
        // la contraseña nueva. Al guardarla llega userUpdated y sigue a su
        // inicio según su rol.
        if (snapshot.data?.event == AuthChangeEvent.passwordRecovery) {
          return _listo(NuevaContrasenaView(onListo: () {}));
        }

        // 3. Si la sesión existe, verifica el perfil y el rol
        return FutureBuilder<Map<String, dynamic>?>(
          future: _checkUserProfileAndRole(session.user.id, authService),
          builder: (context, userSnapshot) {
            if (userSnapshot.connectionState == ConnectionState.waiting) {
              return const _Esperando(texto: 'Preparando todo a tu medida...');
            }

            final data = userSnapshot.data;

            // Si hay error leyendo la BD, devolver al login por seguridad
            if (data == null) {
              return _listo(const LoginView());
            }


            // Usuario nuevo de Google 
            if (data['profile_exists'] == false) {
              return _listo(const RegisterView());
            }

            final membership = data['membership'];

            // Usuario sin taller asignado 
            if (membership == null) {
              return _listo(const ClientMainView());
            }

            // Usuario pertenece a un taller 
            final role = membership['role'] ?? 'client';
            final tallerId = membership['taller_id'] ?? '';

            if (role == 'admin') {
              return _listo(AdminMainView(tallerId: tallerId));
            }

            if (role == 'receptionist') {
              return _listo(RecepcionMainView(tallerId: tallerId));
            }

            if (role == 'tailor') {
              return _listo(TailorMainView(
                tallerId: tallerId,
                rol: AppRole.fromString(role),
              ));
            }

            return _listo(const ClientMainView());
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
/// Mientras se revisa la sesión (por ejemplo al cerrar sesión): el logo y
/// una línea de carga sobre el fondo marfil.
class _Esperando extends StatelessWidget {
  final String? texto;

  const _Esperando({this.texto});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.marfil,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(LogoModistapp.verde, height: 72),
            const SizedBox(height: 18),
            const MarcaModistapp(tamano: 20),
            const SizedBox(height: 26),
            const SizedBox(
              width: 140,
              child: LinearProgressIndicator(minHeight: 2, color: AppColors.musgo, backgroundColor: AppColors.lino),
            ),
            if (texto != null) ...[
              const SizedBox(height: 14),
              Text(texto!, style: AppTextos.etiquetaSuave),
            ],
          ],
        ),
      ),
    );
  }
}
