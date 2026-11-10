import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/auth_service.dart';
import '../../shared/widgets/widgets.dart';
import 'widgets/auth_logo.dart';
import 'recuperar_contrasena_view.dart';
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
  final _supabase = Supabase.instance.client;

  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _isLoadingGoogle = false;

  final _formKey = GlobalKey<FormState>();
  final _focoClave = FocusNode();
  final Color primaryGreen = const Color(0xFF1A4331);

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _focoClave.dispose();
    super.dispose();
  }

  /// Con el botón o con Enter en la contraseña.
  Future<void> _iniciarSesion() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isLoading = true);

    try {
      await _authService.signInWithEmail(
        email: _emailController.text,
        password: _passwordController.text,
      );
      // La navegación es manejada automáticamente por AuthGate
      // al escuchar el cambio de sesión en onAuthStateChange.
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(AuthService.getReadableErrorMessage(error)),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _recuperarContrasena() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RecuperarContrasenaView(correoInicial: _emailController.text),
      ),
    );
  }

  Future<void> _signInWithGoogle() async {
    setState(() => _isLoadingGoogle = true);
    try {
      await _supabase.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: kIsWeb 
            ? null 
            : 'io.supabase.modistapp://login-callback', 
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al conectar con Google: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingGoogle = false);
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
                      // Enter en el correo pasa a la contraseña
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      onSubmitted: (_) => _focoClave.requestFocus(),
                      validator: validarCorreo,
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
                      onForgot: _recuperarContrasena,
                      focusNode: _focoClave,
                      // Enter en la contraseña inicia sesión
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _iniciarSesion(),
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
                      onPressed: _iniciarSesion,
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
                      text: _isLoadingGoogle ? 'Conectando...' : 'Continuar con Google',
                      icon: _isLoadingGoogle 
                          ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.g_mobiledata, color: Colors.red, size: 32),
                      onPressed: _isLoadingGoogle ? () {} : _signInWithGoogle, 
                    ),
                    const SizedBox(height: 12),
                    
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