import 'package:flutter/material.dart';
import '../../shared/widgets/primary_button.dart';
import 'auth_gate.dart';

class VerifyEmailView extends StatelessWidget {
  const VerifyEmailView({super.key});

  @override
  Widget build(BuildContext context) {
    const Color primaryGreen = Color(0xFF314C3B);
    const Color textGrey = Color(0xFF6E776C);
    const Color textDark = Color(0xFF1E2A22);
    const Color bgColor = Color(0xFFF7F3EA);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: true,
        title: const Text(
          'PASO 2 DE 2',
          style: TextStyle(
            color: Color(0xFF9AA096),
            fontSize: 12,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
            child: Container(
              padding: const EdgeInsets.all(32.0),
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Ícono destacado en el centro
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: primaryGreen.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.mark_email_read_outlined,
                      color: primaryGreen,
                      size: 48,
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Título
                  const Text(
                    '¡Verifica tu correo electrónico!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Cormorant',
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: textDark,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Texto descriptivo
                  const Text(
                    'Hemos enviado un enlace de confirmación a tu correo. Por favor, haz clic en el enlace para activar tu cuenta.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: textGrey,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 36),

                  // Botón principal
                  PrimaryButton(
                    text: 'Ya verifiqué mi cuenta',
                    onPressed: () {
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(builder: (_) => const AuthGate()),
                        (route) => false,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
