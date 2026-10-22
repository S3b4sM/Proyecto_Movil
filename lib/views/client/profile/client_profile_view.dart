import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth/login_view.dart';

/// Vista de perfil del cliente con datos de usuario y menú de opciones.
class ClientProfileView extends StatefulWidget {
  const ClientProfileView({super.key});

  @override
  State<ClientProfileView> createState() => _ClientProfileViewState();
}

class _ClientProfileViewState extends State<ClientProfileView> {
  bool _isLoggingOut = false;

  static const Color primaryGreen = Color(0xFF1A4331);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGrey = Color(0xFF64748B);
  static const Color textLightGrey = Color(0xFF94A3B8);
  static const Color bgColor = Color(0xFFF8FAFC);
  static const Color borderColor = Color(0xFFE2E8F0);

  /// Cierra la sesión activa en Supabase y redirige a LoginView borrando el historial.
  Future<void> _handleSignOut() async {
    if (_isLoggingOut) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    setState(() => _isLoggingOut = true);

    try {
      await Supabase.instance.client.auth.signOut();

      navigator.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginView()),
        (route) => false,
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Error al cerrar sesión: $e'),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoggingOut = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final fullName =
        (user?.userMetadata?['full_name'] as String?)?.trim().isNotEmpty == true
            ? user!.userMetadata!['full_name'] as String
            : 'Usuario Modistapp';
    final email = user?.email ?? '';

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text(
          'Mi Perfil',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontWeight: FontWeight.bold,
            color: textDark,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Center(
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: primaryGreen.withValues(alpha: 0.1),
                    child: const Icon(
                      Icons.person,
                      size: 44,
                      color: primaryGreen,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    fullName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: textDark,
                    ),
                  ),
                  if (email.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      email,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: textGrey,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  const Text(
                    'Gestiona tus medidas, direcciones y cuenta.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: textLightGrey,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),

            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.0),
                border: Border.all(color: borderColor),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // 1. Mis Medidas 
                  _buildOptionTile(
                    icon: Icons.accessibility_new,
                    title: 'Mis Medidas',
                    onTap: () {
                      // ignore: avoid_print
                      print('Navegar a Mis Medidas');
                    },
                  ),
                  const Divider(height: 1, indent: 56, endIndent: 16, color: borderColor),

                  // 2. Mis Direcciones
                  _buildOptionTile(
                    icon: Icons.location_on_outlined,
                    title: 'Mis Direcciones',
                    onTap: () {
                      // ignore: avoid_print
                      print('Navegar a Mis Direcciones');
                    },
                  ),
                  const Divider(height: 1, indent: 56, endIndent: 16, color: borderColor),

                  // 3. Editar Cuenta
                  _buildOptionTile(
                    icon: Icons.manage_accounts_outlined,
                    title: 'Editar Cuenta',
                    onTap: () {
                      // ignore: avoid_print
                      print('Navegar a Editar Cuenta');
                    },
                  ),
                  const Divider(height: 1, indent: 56, endIndent: 16, color: borderColor),

                  // 4. Configuración
                  _buildOptionTile(
                    icon: Icons.settings_outlined,
                    title: 'Configuración',
                    onTap: () {
                      // ignore: avoid_print
                      print('Navegar a Configuración');
                    },
                  ),

                  // DIVISOR PARA LA ACCIÓN DESTRUCTIVA
                  const Divider(height: 1, color: borderColor),

                  // PASO 4: CERRAR SESIÓN
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.logout,
                        color: Colors.red.shade400,
                        size: 22,
                      ),
                    ),
                    title: Text(
                      'Cerrar sesión',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.red.shade400,
                      ),
                    ),
                    trailing: _isLoggingOut
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.red.shade400,
                            ),
                          )
                        : null,
                    onTap: _isLoggingOut ? null : _handleSignOut,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Construye un ListTile estilizado para cada opción del menú.
  Widget _buildOptionTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 2.0),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: primaryGreen.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          color: primaryGreen,
          size: 22,
        ),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: textDark,
        ),
      ),
      trailing: const Icon(
        Icons.chevron_right,
        color: textLightGrey,
        size: 22,
      ),
      onTap: onTap,
    );
  }
}
