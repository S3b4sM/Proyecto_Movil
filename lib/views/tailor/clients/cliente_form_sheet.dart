import 'package:flutter/material.dart';
import '../../../controllers/tailor_clientes_controller.dart';
import '../../../core/app_colors.dart';
import '../../../models/cliente.dart';
import '../../../shared/widgets/formulario_widgets.dart';

/// Abre el formulario de cliente (nuevo o [existente]). Devuelve el
/// cliente guardado, o null si se canceló.
Future<Cliente?> mostrarClienteForm(
  BuildContext context,
  TailorClientesController controller, {
  Cliente? existente,
}) {
  return showModalBottomSheet<Cliente>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ClienteFormSheet(controller: controller, existente: existente),
  );
}

class ClienteFormSheet extends StatefulWidget {
  final TailorClientesController controller;
  final Cliente? existente;

  const ClienteFormSheet({super.key, required this.controller, this.existente});

  @override
  State<ClienteFormSheet> createState() => _ClienteFormSheetState();
}

class _ClienteFormSheetState extends State<ClienteFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _telefonoCtrl;

  @override
  void initState() {
    super.initState();
    final c = widget.existente;
    _nombreCtrl = TextEditingController(text: c?.nombreCompleto ?? '');
    _emailCtrl = TextEditingController(text: c?.email ?? '');
    _telefonoCtrl = TextEditingController(text: c?.telefono ?? '');
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _emailCtrl.dispose();
    _telefonoCtrl.dispose();
    super.dispose();
  }

  String? _validarEmail(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return null;
    final valido = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t);
    return valido ? null : 'Correo no válido';
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    final error = await widget.controller.guardar(
      existente: widget.existente,
      nombreCompleto: _nombreCtrl.text,
      email: _emailCtrl.text,
      telefono: _telefonoCtrl.text,
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(widget.controller.ultimoGuardado);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return HojaInferior(
      titulo: widget.existente == null ? 'Nuevo cliente' : 'Editar cliente',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _nombreCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: decoracionCampo('Nombre completo', Icons.person_outline),
              validator: (v) => (v == null || v.trim().length < 2)
                  ? 'Escribe el nombre del cliente'
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _telefonoCtrl,
              keyboardType: TextInputType.phone,
              decoration: decoracionCampo('Teléfono (opcional)', Icons.phone_outlined),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: decoracionCampo('Correo (opcional)', Icons.mail_outline),
              validator: _validarEmail,
            ),
            const SizedBox(height: 8),
            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 16, color: AppColors.textoGris),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Con el correo que el cliente usa en Modistapp, verás las '
                    'medidas que él registró y podrán chatear.',
                    style: TextStyle(fontSize: 12, color: AppColors.textoGris),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) => BotonGuardar(
                texto: widget.existente == null ? 'Agregar cliente' : 'Guardar cambios',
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
