import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/app_colors.dart';
import '../../services/auth_service.dart';
import '../../shared/widgets/widgets.dart';

enum _Paso { correo, codigo, nueva }

/// Recuperar la contraseña, igual para clientes, sastres y administradores:
/// 1) se escribe el correo y llega un código; 2) se escribe el código;
/// 3) se elige la contraseña nueva y se entra a la app.
class RecuperarContrasenaView extends StatefulWidget {
  /// Correo que ya se había escrito en el inicio de sesión.
  final String correoInicial;

  const RecuperarContrasenaView({super.key, this.correoInicial = ''});

  @override
  State<RecuperarContrasenaView> createState() => _RecuperarContrasenaViewState();
}

class _RecuperarContrasenaViewState extends State<RecuperarContrasenaView> {
  late final _auth = AuthService();
  final _formulario = GlobalKey<FormState>();
  late final _correo = TextEditingController(text: widget.correoInicial.trim());
  final _codigo = TextEditingController();

  _Paso _paso = _Paso.correo;
  bool _cargando = false;

  /// Segundos que faltan para poder pedir otro código.
  int _espera = 0;
  Timer? _reloj;

  @override
  void dispose() {
    _reloj?.cancel();
    _correo.dispose();
    _codigo.dispose();
    super.dispose();
  }

  void _error(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(AuthService.getReadableErrorMessage(e)),
      backgroundColor: AppColors.error,
    ));
  }

  void _contarEspera() {
    _reloj?.cancel();
    setState(() => _espera = 60);
    _reloj = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _espera <= 1) {
        t.cancel();
        if (mounted) setState(() => _espera = 0);
        return;
      }
      setState(() => _espera--);
    });
  }

  Future<void> _enviarCodigo() async {
    if (_cargando || !_formulario.currentState!.validate()) return;
    setState(() => _cargando = true);
    try {
      await _auth.enviarCodigoRecuperacion(_correo.text, web: kIsWeb);
      if (!mounted) return;
      _codigo.clear();
      setState(() => _paso = _Paso.codigo);
      _contarEspera();
    } catch (e) {
      _error(e);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _verificarCodigo() async {
    if (_cargando || !_formulario.currentState!.validate()) return;
    setState(() => _cargando = true);
    try {
      await _auth.verificarCodigoRecuperacion(_correo.text, _codigo.text);
      if (mounted) setState(() => _paso = _Paso.nueva);
    } catch (e) {
      _error(e);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  /// Salir antes de crear la contraseña cierra la sesión que abrió el código.
  Future<void> _salir() async {
    if (_paso == _Paso.nueva) await _auth.signOut();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _paso != _Paso.nueva,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) _salir();
      },
      child: Scaffold(
        backgroundColor: AppColors.bgColor,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          foregroundColor: AppColors.textDark,
          leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: _salir),
          centerTitle: true,
          title: Text(
            'PASO ${_paso.index + 1} DE 3',
            style: const TextStyle(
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
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 25,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: switch (_paso) {
                      _Paso.correo => _pasoCorreo(),
                      _Paso.codigo => _pasoCodigo(),
                      _Paso.nueva => NuevaContrasenaForm(
                          onListo: () => Navigator.of(context).popUntil((r) => r.isFirst),
                        ),
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pasoCorreo() {
    return Form(
      key: _formulario,
      child: Column(
        key: const ValueKey('correo'),
        mainAxisSize: MainAxisSize.min,
        children: [
          const _Encabezado(
            icono: Icons.lock_reset_rounded,
            titulo: '¿Olvidaste tu contraseña?',
            texto: 'Escribe el correo con el que te registraste. Te enviaremos un código '
                'para crear una contraseña nueva.',
          ),
          CustomTextField(
            controller: _correo,
            label: 'Correo electrónico',
            hint: 'ejemplo@correo.com',
            icon: Icons.mail_outline,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.send,
            autofillHints: const [AutofillHints.email],
            onSubmitted: (_) => _enviarCodigo(),
            validator: validarCorreo,
          ),
          const SizedBox(height: 24),
          _BotonPrincipal(texto: 'Enviar código', cargando: _cargando, onPressed: _enviarCodigo),
        ],
      ),
    );
  }

  Widget _pasoCodigo() {
    return Form(
      key: _formulario,
      child: Column(
        key: const ValueKey('codigo'),
        mainAxisSize: MainAxisSize.min,
        children: [
          _Encabezado(
            icono: Icons.mark_email_unread_outlined,
            titulo: 'Revisa tu correo',
            texto: 'Enviamos un código a ${_correo.text.trim()}. Escríbelo aquí. '
                'Si no lo ves, busca en Spam o Promociones.',
          ),
          TextFormField(
            controller: _codigo,
            autofocus: true,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
            onFieldSubmitted: (_) => _verificarCodigo(),
            style: const TextStyle(fontSize: 26, letterSpacing: 10, fontWeight: FontWeight.bold),
            validator: (v) => (v ?? '').trim().length < 6 ? 'Escribe el código completo' : null,
            decoration: InputDecoration(
              hintText: '••••••',
              filled: true,
              fillColor: AppColors.bgColor,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.primaryGreen, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 24),
          _BotonPrincipal(texto: 'Verificar código', cargando: _cargando, onPressed: _verificarCodigo),
          const SizedBox(height: 12),
          TextButton(
            onPressed: _espera > 0 || _cargando ? null : _enviarCodigo,
            style: TextButton.styleFrom(foregroundColor: AppColors.primaryGreen),
            child: Text(_espera > 0 ? 'Reenviar código en $_espera s' : 'Reenviar código'),
          ),
          TextButton(
            onPressed: _cargando ? null : () => setState(() => _paso = _Paso.correo),
            style: TextButton.styleFrom(foregroundColor: AppColors.textGrey),
            child: const Text('Cambiar el correo'),
          ),
          const SizedBox(height: 4),
          const Text(
            'También puedes abrir el enlace del correo desde este mismo dispositivo.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppColors.textGrey),
          ),
        ],
      ),
    );
  }
}

/// Correo con formato válido (también lo usa el inicio de sesión).
String? validarCorreo(String? valor) {
  final v = valor?.trim() ?? '';
  if (v.isEmpty) return 'El correo es obligatorio';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)) return 'Por favor ingresa un correo válido';
  return null;
}

/// Último paso: la contraseña nueva. Se usa después del código y también
/// cuando se entra con el enlace del correo.
class NuevaContrasenaForm extends StatefulWidget {
  final VoidCallback onListo;

  const NuevaContrasenaForm({super.key, required this.onListo});

  @override
  State<NuevaContrasenaForm> createState() => _NuevaContrasenaFormState();
}

class _NuevaContrasenaFormState extends State<NuevaContrasenaForm> {
  late final _auth = AuthService();
  final _formulario = GlobalKey<FormState>();
  final _nueva = TextEditingController();
  final _repetida = TextEditingController();
  final _focoRepetida = FocusNode();
  bool _oculta = true;
  bool _cargando = false;

  @override
  void dispose() {
    _nueva.dispose();
    _repetida.dispose();
    _focoRepetida.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_cargando || !_formulario.currentState!.validate()) return;
    setState(() => _cargando = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _auth.cambiarContrasena(_nueva.text);
      messenger.showSnackBar(const SnackBar(
        content: Text('¡Listo! Tu contraseña se cambió.'),
        backgroundColor: AppColors.primaryGreen,
      ));
      widget.onListo();
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text(AuthService.getReadableErrorMessage(e)),
        backgroundColor: AppColors.error,
      ));
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formulario,
      child: Column(
        key: const ValueKey('nueva'),
        mainAxisSize: MainAxisSize.min,
        children: [
          const _Encabezado(
            icono: Icons.verified_user_outlined,
            titulo: 'Crea tu contraseña nueva',
            texto: 'Usa al menos 6 caracteres. Después entrarás directo a tu cuenta.',
          ),
          CustomTextField(
            controller: _nueva,
            label: 'Contraseña nueva',
            hint: '••••••••',
            icon: Icons.lock_outline,
            obscureText: _oculta,
            onToggleVisibility: () => setState(() => _oculta = !_oculta),
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            onSubmitted: (_) => _focoRepetida.requestFocus(),
            validator: (v) => (v ?? '').length < 6 ? 'Mínimo 6 caracteres' : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _repetida,
            focusNode: _focoRepetida,
            obscureText: _oculta,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _guardar(),
            validator: (v) => v != _nueva.text ? 'Las contraseñas no coinciden' : null,
            decoration: InputDecoration(
              labelText: 'Repite la contraseña',
              prefixIcon: const Icon(Icons.lock_outline, size: 20),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.primaryGreen, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 24),
          _BotonPrincipal(texto: 'Guardar y entrar', cargando: _cargando, onPressed: _guardar),
        ],
      ),
    );
  }
}

/// Pantalla completa para cuando se entra con el enlace del correo.
class NuevaContrasenaView extends StatelessWidget {
  final VoidCallback onListo;

  const NuevaContrasenaView({super.key, required this.onListo});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: NuevaContrasenaForm(onListo: onListo),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Encabezado extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String texto;

  const _Encabezado({required this.icono, required this.titulo, required this.texto});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.primaryGreen.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icono, color: AppColors.primaryGreen, size: 36),
          ),
          const SizedBox(height: 18),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Cormorant',
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: AppColors.textGrey, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _BotonPrincipal extends StatelessWidget {
  final String texto;
  final bool cargando;
  final VoidCallback onPressed;

  const _BotonPrincipal({required this.texto, required this.cargando, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: FilledButton(
        onPressed: cargando ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryGreen,
          disabledBackgroundColor: AppColors.primaryGreen.withValues(alpha: 0.6),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: cargando
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.4),
              )
            : Text(texto, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
      ),
    );
  }
}
