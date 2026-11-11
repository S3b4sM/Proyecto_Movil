import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_colors.dart';
import '../../core/app_tema.dart';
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
  final Color primaryGreen = const Color(0xFF314C3B);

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
          backgroundColor: const Color(0xFFB4483C),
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
      backgroundColor: const Color(0xFFF7F3EA),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28.0, vertical: 36.0),
            // Sin tarjeta ni sombra: el formulario va sobre el marfil,
            // como una página de revista
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const AuthLogo(),
                    const SizedBox(height: 34),

                    // Encabezado
                    const Text(
                      'Bienvenido de nuevo',
                      textAlign: TextAlign.center,
                      style: AppTextos.titulo,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Ingresa a tu cuenta para gestionar tus prendas\ny pedidos a medida.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: AppColors.textGrey, height: 1.5),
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
                        Expanded(child: Divider(color: Color(0xFFE2DED2), thickness: 1)),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16.0),
                          child: Text(
                            'O continuar con',
                            style: TextStyle(
                              color: Color(0xFF6E776C),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Expanded(child: Divider(color: Color(0xFFE2DED2), thickness: 1)),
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
                        const Text('¿No tienes una cuenta? ', style: TextStyle(color: Color(0xFF6E776C), fontSize: 14)),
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