import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../../controllers/sastre_perfil_controller.dart';
import '../../../core/app_colors.dart';
import '../../../models/prenda.dart';
import '../../../shared/widgets/formulario_widgets.dart';

/// Abre el formulario para agregar un trabajo al catálogo o editar
/// [existente]. Devuelve true si se guardó.
Future<bool?> mostrarTrabajoSheet(
  BuildContext context,
  SastrePerfilController controller, {
  Prenda? existente,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => TrabajoSheet(controller: controller, existente: existente),
  );
}

class TrabajoSheet extends StatefulWidget {
  final SastrePerfilController controller;
  final Prenda? existente;

  const TrabajoSheet({super.key, required this.controller, this.existente});

  @override
  State<TrabajoSheet> createState() => _TrabajoSheetState();
}

class _TrabajoSheetState extends State<TrabajoSheet> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _precioCtrl;
  late final TextEditingController _descripcionCtrl;

  XFile? _imagen;
  Uint8List? _vistaPrevia;

  bool get _editando => widget.existente != null;

  @override
  void initState() {
    super.initState();
    final t = widget.existente;
    _nombreCtrl = TextEditingController(text: t?.nombre ?? '');
    _precioCtrl = TextEditingController(
      text: t == null || t.precioBase <= 0 ? '' : t.precioBase.round().toString(),
    );
    _descripcionCtrl = TextEditingController(text: t?.descripcion ?? '');
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _precioCtrl.dispose();
    _descripcionCtrl.dispose();
    super.dispose();
  }

  Future<void> _elegirFoto() async {
    final imagen = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1600,
    );
    if (imagen == null) return;
    final bytes = await imagen.readAsBytes();
    setState(() {
      _imagen = imagen;
      _vistaPrevia = bytes;
    });
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    final error = await widget.controller.guardarTrabajo(
      existente: widget.existente,
      nombre: _nombreCtrl.text,
      descripcion: _descripcionCtrl.text,
      precioBase: parsearPrecio(_precioCtrl.text),
      imagen: _imagen,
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
    final urlActual = widget.existente?.imagenUrl;

    return HojaInferior(
      titulo: _editando ? 'Editar trabajo' : 'Nuevo trabajo',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Foto del trabajo: toca para elegir o cambiar
            Material(
              color: AppColors.verdeSuave,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _elegirFoto,
                child: AspectRatio(
                  aspectRatio: 16 / 10,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_vistaPrevia != null)
                        Image.memory(_vistaPrevia!, fit: BoxFit.cover)
                      else if (urlActual != null)
                        Image.network(urlActual, fit: BoxFit.cover)
                      else
                        const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_photo_alternate_outlined,
                                size: 40, color: AppColors.verde),
                            SizedBox(height: 8),
                            Text(
                              'Agregar foto del trabajo',
                              style: TextStyle(
                                color: AppColors.verde,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      if (_vistaPrevia != null || urlActual != null)
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.photo_camera,
                                    size: 16, color: Colors.white),
                                SizedBox(width: 6),
                                Text(
                                  'Cambiar foto',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nombreCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: decoracionCampo('Nombre del trabajo', Icons.checkroom_outlined),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Ponle un nombre' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _precioCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: decoracionCampo(
                'Precio de referencia (opcional)',
                Icons.payments_outlined,
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _descripcionCtrl,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: decoracionCampo(
                'Descripción (tela, detalles, tiempo...)',
                Icons.notes,
              ),
            ),
            const SizedBox(height: 24),
            ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) => BotonGuardar(
                texto: _editando ? 'Guardar cambios' : 'Agregar al catálogo',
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
