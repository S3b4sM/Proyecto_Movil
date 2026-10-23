import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/auth_service.dart';
import '../../shared/widgets/widgets.dart';
import '../client/client_main_view.dart';
import '../tailor/tailor_main_view.dart';
import 'widgets/auth_logo.dart';
import 'register_view.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();

  bool _obscurePassword = true;
  bool _isLoading = false;

  final _formKey = GlobalKey<FormState>(); 
  final Color primaryGreen = const Color(0xFF1A4331);

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Redirección inteligente tras el login según el rol en Supabase (taller_members)
  Future<void> _handlePostLogin(
    NavigatorState navigator,
    ScaffoldMessengerState messenger,
  ) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    try {
      // Buscar si el usuario es miembro de algún taller y obtener su rol y taller_id
      Map<String, dynamic>? memberData;
      try {
        memberData = await Supabase.instance.client
            .from('taller_members')
            .select('taller_id, rol')
            .eq('user_id', user.id)
            .maybeSingle();
      } catch (_) {
        // Fallback por si la columna en la BD se llama 'role' en lugar de 'rol'
        memberData = await Supabase.instance.client
            .from('taller_members')
            .select('taller_id, role')
            .eq('user_id', user.id)
            .maybeSingle();
      }

      final String? userRole =
          memberData?['rol'] as String? ?? memberData?['role'] as String?;

      if (memberData != null && memberData['taller_id'] != null) {
        // Es un Sastre o Admin de Taller con taller vinculado -> Redirigir a TailorMainView
        final String tallerId = memberData['taller_id'] as String;
        navigator.pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) => TailorMainView(tallerId: tallerId),
          ),
          (route) => false,
        );
      } else {
        // Redirigir directamente a TailorMainView con ID de prueba para testear la interfaz del Sastre
        navigator.pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) => const TailorMainView(tallerId: 'taller-demo-001'),
          ),
          (route) => false,
        );
      }
    } catch (e) {
      // En caso de cualquier fallo de conexión o permisos, redirigir a TailorMainView de prueba
      navigator.pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const TailorMainView(tallerId: 'taller-demo-001'),
        ),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 40.0),
            child: Container(
              padding: const EdgeInsets.all(24.0),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24.0),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 25,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const AuthLogo(),
                    const SizedBox(height: 24),

                    // Encabezado
                    const Text(
                      'Bienvenido',
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Ingresa a tu cuenta para gestionar tus prendas\ny pedidos a medida.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: Color(0xFF64748B), height: 1.5),
                    ),
                    const SizedBox(height: 32),

                    // Campo correo
                    CustomTextField(
                      controller: _emailController,
                      label: 'Correo electrónico',
                      hint: 'ejemplo@correo.com',
                      icon: Icons.mail_outline,
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'El correo es obligatorio';
                        }
                        if (!value.contains('@')) {
                          return 'Por favor ingresa un correo válido';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 20),

                    // Campo clave
                    CustomTextField(
                      controller: _passwordController,
                      label: 'Contraseña',
                      hint: '••••••••',
                      icon: Icons.lock_outline,
                      obscureText: _obscurePassword,
                      showForgotLink: true,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'La contraseña es obligatoria';
                        }
                        return null;
                      },
                      onToggleVisibility: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    ),
                    const SizedBox(height: 28),

                    // Botón login
                    PrimaryButton(
                      text: _isLoading ? 'Iniciando sesión...' : 'Iniciar Sesión',
                      onPressed: _isLoading
                          ? () {}
                          : () async {
                              if (!_formKey.currentState!.validate()) return;

                              final messenger = ScaffoldMessenger.of(context);
                              final navigator = Navigator.of(context);
                              setState(() => _isLoading = true);

                              try {
                                await _authService.signInWithEmail(
                                  email: _emailController.text,
                                  password: _passwordController.text,
                                );

                                await _handlePostLogin(navigator, messenger);
                              } catch (error) {
                                final errorMessage =
                                    AuthService.getReadableErrorMessage(error);

                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(errorMessage),
                                    backgroundColor: const Color(0xFFEF4444),
                                  ),
                                );
                              } finally {
                                if (mounted) {
                                  setState(() => _isLoading = false);
                                }
                              }
                            },
                    ),
                    const SizedBox(height: 24),

                    // Separador
                    Row(
                      children: const [
                        Expanded(child: Divider(color: Color(0xFFE2E8F0), thickness: 1)),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16.0),
                          child: Text(
                            'O continuar con',
                            style: TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Expanded(child: Divider(color: Color(0xFFE2E8F0), thickness: 1)),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Botones sociales
                    SocialButton(
                      text: 'Continuar con Google',
                      icon: const Icon(Icons.g_mobiledata, color: Colors.red, size: 32),
                      onPressed: () {
                        //TODO: Google Sign-In
                      },
                    ),
                    const SizedBox(height: 12),
                    
                    SocialButton(
                      text: 'Continuar con Apple',
                      icon: const Icon(Icons.apple, color: Colors.black, size: 24),
                      onPressed: () {
                        //TODO: Apple Sign-In
                      },
                    ),
                    const SizedBox(height: 32),

                    // Footer
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('¿No tienes una cuenta? ', style: TextStyle(color: Color(0xFF64748B), fontSize: 14)),
                        GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const RegisterView()),
                            );
                          },
                          child: Text(
                            'Regístrate aquí',
                            style: TextStyle(color: primaryGreen, fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
