import 'package:flutter/material.dart';
import '../../../controllers/sastre_perfil_controller.dart';
import '../../../core/app_colors.dart';
import '../../../shared/widgets/formulario_widgets.dart';

/// Abre el formulario de cambio de contraseña. Devuelve true si se cambió.
Future<bool?> mostrarCambiarContrasena(
  BuildContext context,
  SastrePerfilController controller,
) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => CambiarContrasenaSheet(controller: controller),
  );
}

class CambiarContrasenaSheet extends StatefulWidget {
  final SastrePerfilController controller;

  const CambiarContrasenaSheet({super.key, required this.controller});

  @override
  State<CambiarContrasenaSheet> createState() => _CambiarContrasenaSheetState();
}

class _CambiarContrasenaSheetState extends State<CambiarContrasenaSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nuevaCtrl = TextEditingController();
  final _confirmarCtrl = TextEditingController();
  bool _oculta = true;

  @override
  void dispose() {
    _nuevaCtrl.dispose();
    _confirmarCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    final error = await widget.controller.cambiarContrasena(_nuevaCtrl.text);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: AppColors.error),
      );
    }
  }

  InputDecoration _decoracion(String etiqueta) =>
      decoracionCampo(etiqueta, Icons.lock_outline).copyWith(
        suffixIcon: IconButton(
          icon: Icon(_oculta ? Icons.visibility_off : Icons.visibility),
          onPressed: () => setState(() => _oculta = !_oculta),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return HojaInferior(
      titulo: 'Cambiar contraseña',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Usa al menos 6 caracteres. Seguirás con la sesión iniciada en '
              'este dispositivo.',
              style: TextStyle(color: AppColors.textoGris, height: 1.4),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nuevaCtrl,
              obscureText: _oculta,
              decoration: _decoracion('Nueva contraseña'),
              validator: (v) => (v == null || v.length < 6)
                  ? 'Debe tener al menos 6 caracteres'
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _confirmarCtrl,
              obscureText: _oculta,
              decoration: _decoracion('Confirmar contraseña'),
              validator: (v) =>
                  v != _nuevaCtrl.text ? 'Las contraseñas no coinciden' : null,
            ),
            const SizedBox(height: 24),
            ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) => BotonGuardar(
                texto: 'Cambiar contraseña',
                guardando: widget.controller.guardando,
                onPressed: _guardar,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
