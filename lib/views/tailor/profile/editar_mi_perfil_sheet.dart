import 'package:flutter/material.dart';
import '../../../controllers/sastre_perfil_controller.dart';
import '../../../core/app_colors.dart';
import '../../../shared/widgets/formulario_widgets.dart';

/// Abre el formulario del perfil personal. Devuelve true si se guardó.
Future<bool?> mostrarEditarMiPerfil(
  BuildContext context,
  SastrePerfilController controller,
) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => EditarMiPerfilSheet(controller: controller),
  );
}

class EditarMiPerfilSheet extends StatefulWidget {
  final SastrePerfilController controller;

  const EditarMiPerfilSheet({super.key, required this.controller});

  @override
  State<EditarMiPerfilSheet> createState() => _EditarMiPerfilSheetState();
}

class _EditarMiPerfilSheetState extends State<EditarMiPerfilSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _telefonoCtrl;
  late final TextEditingController _ciudadCtrl;

  @override
  void initState() {
    super.initState();
    final perfil = widget.controller.perfil!;
    _nombreCtrl = TextEditingController(text: perfil.fullName);
    _telefonoCtrl = TextEditingController(text: perfil.phone ?? '');
    _ciudadCtrl = TextEditingController(text: perfil.city ?? '');
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _telefonoCtrl.dispose();
    _ciudadCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    final error = await widget.controller.guardarPerfil(
      fullName: _nombreCtrl.text,
      phone: _telefonoCtrl.text,
      city: _ciudadCtrl.text,
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return HojaInferior(
      titulo: 'Editar mi perfil',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _nombreCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: decoracionCampo('Nombre completo', Icons.person_outline),
              validator: (v) => (v == null || v.trim().length < 3)
                  ? 'Escribe tu nombre completo'
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _telefonoCtrl,
              keyboardType: TextInputType.phone,
              decoration: decoracionCampo('Teléfono', Icons.phone_outlined),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _ciudadCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: decoracionCampo('Ciudad', Icons.location_city_outlined),
            ),
            const SizedBox(height: 24),
            ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) => BotonGuardar(
                texto: 'Guardar cambios',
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
