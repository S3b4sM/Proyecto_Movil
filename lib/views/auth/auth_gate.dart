import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_colors.dart';
import '../../core/app_error.dart';
import '../../models/taller_member.dart';
import '../../models/usuario.dart';
import '../../services/auth_service.dart';
import '../admin/admin_main_view.dart';
import '../client/client_main_view.dart';
import '../tailor/tailor_main_view.dart';
import 'login_view.dart';

/// Enrutador principal de la app basado en autenticación y roles.
///
/// Escucha los cambios de sesión de Supabase: sin sesión muestra el
/// login; con sesión consulta la membresía del usuario y abre su
/// pantalla (admin, personal del taller o cliente). Solo vuelve a
/// consultar cuando cambia el usuario, no en cada renovación del token,
/// para no reconstruir la pantalla abierta.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _authService = AuthService();
  late final StreamSubscription<AuthState> _suscripcion;

  String? _userId;
  Future<TallerMember?>? _membresia;

  @override
  void initState() {
    super.initState();
    _userId = _authService.currentUser?.id;
    if (_userId != null) _membresia = _authService.obtenerMembresia();
    _suscripcion = _authService.authStateChanges.listen((estado) {
      _actualizarUsuario(estado.session?.user.id);
    });
  }

  void _actualizarUsuario(String? userId) {
    if (userId == _userId || !mounted) return;
    setState(() {
      _userId = userId;
      _membresia = userId == null ? null : _authService.obtenerMembresia();
    });
  }

  void _reintentar() {
    setState(() => _membresia = _authService.obtenerMembresia());
  }

  @override
  void dispose() {
    _suscripcion.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final membresia = _membresia;
    if (_userId == null || membresia == null) return const LoginView();

    return FutureBuilder<TallerMember?>(
      future: membresia,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _Verificando();
        }
        if (snapshot.hasError) {
          return _Error(
            mensaje: mensajeDeError(snapshot.error!),
            onReintentar: _reintentar,
            onCerrarSesion: _authService.signOut,
          );
        }

        // Sin membresía en un taller, el usuario es cliente
        final miembro = snapshot.data;
        if (miembro == null) return const ClientMainView();

        // El dueño / administrador tiene su propio panel
        if (miembro.role == AppRole.admin) {
          return AdminMainView(tallerId: miembro.tallerId);
        }

<<<<<<< HEAD
        // Sastre o recepcionista
        return TailorMainView(tallerId: miembro.tallerId, rol: miembro.role);
=======
        // Si la sesión existe, consulta la membresía del usuario en taller_members
        return FutureBuilder<Map<String, String>?>(
          future: authService.getUserStaffMembership(session.user.id),
          builder: (context, membershipSnapshot) {
            // Estado de carga del Future
            if (membershipSnapshot.connectionState == ConnectionState.waiting) {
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

            final membership = membershipSnapshot.data;
            if (membership == null) {
              return const ClientMainView();
            }

            final role = membership['role'] ?? 'client';
            final tallerId = membership['taller_id'] ?? '';

            // Si es administrador / dueño del taller
            if (role == 'admin') {
              return AdminMainView(tallerId: tallerId);
            }

            // Si es sastre o recepcionista
            if (role == 'tailor' || role == 'receptionist') {
              return TailorMainView(tallerId: tallerId);
            }

            return const ClientMainView();
          },
        );
>>>>>>> main
      },
    );
  }
}

class _Verificando extends StatelessWidget {
  const _Verificando();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.fondo,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: AppColors.verde),
            SizedBox(height: 16),
            Text(
              'Verificando permisos de Modistapp...',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppColors.textoGris,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Error extends StatelessWidget {
  final String mensaje;
  final VoidCallback onReintentar;
  final VoidCallback onCerrarSesion;

  const _Error({
    required this.mensaje,
    required this.onReintentar,
    required this.onCerrarSesion,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off, size: 56, color: Colors.grey.shade400),
              const SizedBox(height: 16),
              Text(
                mensaje,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade700, fontSize: 15),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onReintentar,
                icon: const Icon(Icons.refresh, color: AppColors.verde),
                label: const Text(
                  'Reintentar',
                  style: TextStyle(color: AppColors.verde),
                ),
              ),
              TextButton(
                onPressed: onCerrarSesion,
                child: const Text('Cerrar sesión'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
