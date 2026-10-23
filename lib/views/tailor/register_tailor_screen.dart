import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RegisterTailorScreen extends StatefulWidget {
  final String tallerId; // ID del taller donde se vinculará el sastre

  const RegisterTailorScreen({super.key, required this.tallerId});

  @override
  State<RegisterTailorScreen> createState() => _RegisterTailorScreenState();
}

class _RegisterTailorScreenState extends State<RegisterTailorScreen> {
  final _formKey = GlobalKey<FormState>();
  final SupabaseClient _supabase = Supabase.instance.client;

  final TextEditingController _nombreController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false;

  @override
  void dispose() {
    _nombreController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _registrarSastre() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      // 1. Registrar usuario en Supabase Auth
      final AuthResponse response = await _supabase.auth.signUp(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
        data: {'nombre_completo': _nombreController.text.trim()},
      );

      final user = response.user;
      if (user == null) throw Exception('No se pudo crear el usuario.');

      // 2. Crear perfil en la tabla 'profiles' (si no se crea automáticamente mediante Trigger)
      try {
        await _supabase.from('profiles').upsert({
          'id': user.id,
          'nombre_completo': _nombreController.text.trim(),
          'updated_at': DateTime.now().toIso8601String(),
        });
      } catch (_) {
        // En caso de que profiles sea manejado estrictamente por un Trigger de auth.users
      }

      // 3. Vincular al usuario con el taller en 'taller_members' como 'tailor'
      try {
        await _supabase.from('taller_members').insert({
          'taller_id': widget.tallerId,
          'user_id': user.id,
          'rol': 'tailor', // Rol asignado
        });
      } catch (_) {
        // Fallback por si la columna en la BD se llama 'role' en lugar de 'rol'
        await _supabase.from('taller_members').insert({
          'taller_id': widget.tallerId,
          'user_id': user.id,
          'role': 'tailor',
        });
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sastre registrado exitosamente'),
            backgroundColor: Color(0xFF1A4331),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al registrar sastre: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          'Registrar Sastre',
          style: TextStyle(color: Color(0xFF1A4331)),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF1A4331)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Datos del Nuevo Sastre',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1A4331),
                ),
              ),
              const SizedBox(height: 20),

              TextFormField(
                controller: _nombreController,
                decoration: _inputDecoration(
                  'Nombre completo',
                  Icons.person_outline,
                ),
                validator: (val) =>
                    val == null || val.isEmpty ? 'Ingrese el nombre' : null,
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: _inputDecoration(
                  'Correo electrónico',
                  Icons.email_outlined,
                ),
                validator: (val) => val == null || !val.contains('@')
                    ? 'Ingrese un correo válido'
                    : null,
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _passwordController,
                obscureText: true,
                decoration: _inputDecoration('Contraseña', Icons.lock_outline),
                validator: (val) => val == null || val.length < 6
                    ? 'Mínimo 6 caracteres'
                    : null,
              ),
              const SizedBox(height: 32),

              ElevatedButton(
                onPressed: _isLoading ? null : _registrarSastre,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1A4331),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Text(
                        'Registrar Sastre',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: const Color(0xFF1A4331)),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF1A4331), width: 2),
      ),
    );
  }
}
