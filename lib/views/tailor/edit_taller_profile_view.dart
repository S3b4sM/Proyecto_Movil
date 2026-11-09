import 'package:flutter/material.dart';

import '../../controllers/tailor_profile_controller.dart';
import '../../shared/widgets/widgets.dart';
import '../../shared/widgets/direccion_taller_field.dart';

const _primaryGreen = Color(0xFF1A4331);

/// Formulario para editar los datos del taller. Devuelve `true` al
/// cerrarse si se guardaron cambios.
class EditTallerProfileView extends StatefulWidget {
  final TailorProfileController controller;

  const EditTallerProfileView({super.key, required this.controller});

  @override
  State<EditTallerProfileView> createState() => _EditTallerProfileViewState();
}

class _EditTallerProfileViewState extends State<EditTallerProfileView> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nombreCtrl;
  late final TextEditingController _descripcionCtrl;
  late final TextEditingController _direccionCtrl;
  late final TextEditingController _telefonoCtrl;
  late final TextEditingController _experienciaCtrl;
  String? _especialidad;
  double? _latitude, _longitude;

  @override
  void initState() {
    super.initState();
    final taller = widget.controller.taller!;
    _nombreCtrl = TextEditingController(text: taller.name);
    _descripcionCtrl = TextEditingController(text: taller.description ?? '');
    _direccionCtrl = TextEditingController(text: taller.address ?? '');
    _telefonoCtrl = TextEditingController(text: taller.phone ?? '');
    _experienciaCtrl = TextEditingController(
      text: taller.yearsExperience.toString(),
    );
    _especialidad = taller.specialty;
    _latitude = taller.latitude;
    _longitude = taller.longitude;
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _descripcionCtrl.dispose();
    _direccionCtrl.dispose();
    _telefonoCtrl.dispose();
    _experienciaCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;

    final error = await widget.controller.guardarDatos(
      name: _nombreCtrl.text,
      specialty: _especialidad,
      description: _descripcionCtrl.text,
      address: _direccionCtrl.text,
      latitude: _latitude,
      longitude: _longitude,
      phone: _telefonoCtrl.text,
      yearsExperience: int.parse(_experienciaCtrl.text.trim()),
    );

    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: Colors.red),
      );
    }
  }

  String? _validarNombre(String? valor) {
    if (valor == null || valor.trim().isEmpty) {
      return 'El nombre del taller es obligatorio';
    }
    return null;
  }

  String? _validarExperiencia(String? valor) {
    final anios = int.tryParse(valor?.trim() ?? '');
    if (anios == null || anios < 0) return 'Ingresa un número de años válido';
    if (anios > 80) return 'Revisa los años de experiencia';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: const BackButton(color: Colors.black87),
        title: const Text(
          'Editar perfil',
          style: TextStyle(color: _primaryGreen, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              CustomTextField(
                label: 'Nombre del taller',
                hint: 'Ej. Sastrería Elegance',
                icon: Icons.store_outlined,
                controller: _nombreCtrl,
                validator: _validarNombre,
              ),
              const SizedBox(height: 20),
              SpecialtyDropdown(
                value: _especialidad,
                onChanged: (valor) => setState(() => _especialidad = valor),
              ),
              const SizedBox(height: 20),
              CustomTextField(
                label: 'Descripción',
                hint: 'Cuéntale a tus clientes qué hace especial a tu taller',
                icon: Icons.notes_outlined,
                controller: _descripcionCtrl,
                maxLines: 4,
              ),
              const SizedBox(height: 20),
              DireccionTallerField(
                controller: _direccionCtrl,
                direccionInicial: widget.controller.taller!.address ?? '',
                latitude: widget.controller.taller!.latitude,
                longitude: widget.controller.taller!.longitude,
                onUbicacion: (lat, lng) {
                  _latitude = lat;
                  _longitude = lng;
                },
              ),
              const SizedBox(height: 20),
              CustomTextField(
                label: 'Teléfono',
                hint: 'Ej. 300 123 4567',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                controller: _telefonoCtrl,
              ),
              const SizedBox(height: 20),
              CustomTextField(
                label: 'Años de experiencia',
                hint: 'Ej. 10',
                icon: Icons.workspace_premium_outlined,
                keyboardType: TextInputType.number,
                controller: _experienciaCtrl,
                validator: _validarExperiencia,
              ),
              const SizedBox(height: 32),
              ListenableBuilder(
                listenable: widget.controller,
                builder: (context, _) {
                  if (widget.controller.guardando) {
                    return const Center(
                      child: CircularProgressIndicator(color: _primaryGreen),
                    );
                  }
                  return PrimaryButton(
                    text: 'Guardar cambios',
                    onPressed: _guardar,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
