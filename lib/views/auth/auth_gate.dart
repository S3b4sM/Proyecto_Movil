import 'package:flutter/material.dart';
import '../../core/app_error.dart';
import '../../models/taller_member.dart';
import '../../services/auth_service.dart';
import '../client/client_main_view.dart';
import '../tailor/tailor_main_view.dart';
import 'login_view.dart';

const _primaryGreen = Color(0xFF1A4331);

/// Punto de entrada de la app: si hay una sesión guardada en el
/// dispositivo, lleva al usuario a su pantalla según su rol; si no,
/// muestra el login. También se usa justo después de iniciar sesión.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _authService = AuthService();
  Future<TallerMember?>? _membresia;

  @override
  void initState() {
    super.initState();
    if (_authService.currentSession != null) {
      _membresia = _authService.obtenerMembresia();
    }
  }

  void _reintentar() {
    setState(() => _membresia = _authService.obtenerMembresia());
  }

  Future<void> _cerrarSesion() async {
    await _authService.signOut();
    if (mounted) setState(() => _membresia = null);
  }

  @override
  Widget build(BuildContext context) {
    final membresia = _membresia;
    if (membresia == null) return const LoginView();

    return FutureBuilder<TallerMember?>(
      future: membresia,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: _primaryGreen),
            ),
          );
        }

        if (snapshot.hasError) {
          return _buildError(mensajeDeError(snapshot.error!));
        }

        // Con membresía es personal del taller; sin ella, cliente.
        final miembro = snapshot.data;
        if (miembro != null) {
          return TailorMainView(tallerId: miembro.tallerId, rol: miembro.role);
        }
        return const ClientMainView();
      },
    );
  }

  Widget _buildError(String mensaje) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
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
                onPressed: _reintentar,
                icon: const Icon(Icons.refresh, color: _primaryGreen),
                label: const Text(
                  'Reintentar',
                  style: TextStyle(color: _primaryGreen),
                ),
              ),
              TextButton(
                onPressed: _cerrarSesion,
                child: const Text('Cerrar sesión'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
