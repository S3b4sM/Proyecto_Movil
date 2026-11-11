import 'package:flutter/material.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';
import 'package:modistapp/services/address_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthResponse;

import '../../services/auth_service.dart';
import '../../shared/widgets/widgets.dart';
import 'auth_gate.dart';
import 'verify_email_view.dart';

class RegisterView extends StatefulWidget {
  const RegisterView({super.key});

  @override
  State<RegisterView> createState() => _RegisterViewState();
}

class _RegisterViewState extends State<RegisterView> {
  final _authService = AuthService();

  bool isClientMode = true;
  bool _isLoading = false;

  bool _acceptTerms = false;
  bool _obscurePassword = true;
  String? _selectedSpecialty;

  double? _tailorLatitude;
  double? _tailorLongitude;

  final _clientNameController = TextEditingController();
  final _clientEmailController = TextEditingController();
  final _clientPhoneController = TextEditingController();
  final _clientCityController = TextEditingController();
  final _clientPasswordController = TextEditingController();

  final _tailorNameController = TextEditingController();
  final _tailorTallerNameController = TextEditingController();
  final _tailorAddressController = TextEditingController();
  final _tailorPhoneController = TextEditingController();
  final _tailorExperienceController = TextEditingController();
  final _tailorEmailController = TextEditingController();
  final _tailorPasswordController = TextEditingController();

  // llaves para validación
  final _clientFormKey = GlobalKey<FormState>();
  final _tailorFormKey = GlobalKey<FormState>();

  final Color primaryGreen = const Color(0xFF314C3B);
  final Color textGrey = const Color(0xFF6E776C);
  final Color bgColor = const Color(0xFFF7F3EA);

  @override
  void dispose() {
    _clientNameController.dispose();
    _clientEmailController.dispose();
    _clientPhoneController.dispose();
    _clientCityController.dispose();
    _clientPasswordController.dispose();

    _tailorNameController.dispose();
    _tailorTallerNameController.dispose();
    _tailorAddressController.dispose();
    _tailorPhoneController.dispose();
    _tailorExperienceController.dispose();
    _tailorEmailController.dispose();
    _tailorPasswordController.dispose();
    super.dispose();
  }

  void _continuarTrasRegistro(NavigatorState navigator, AuthResponse response) {
    if (response.session != null) {
      navigator.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AuthGate()),
        (route) => false,
      );
    } else {
      navigator.push(
        MaterialPageRoute(builder: (_) => const VerifyEmailView()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: isClientMode
            ? const Text(
                'PASO 1 DE 2',
                style: TextStyle(
                  color: Color(0xFF9AA096),
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFF314C3B),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'CUENTA PROFESIONAL',
                    style: TextStyle(
                      color: Color(0xFF314C3B),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildHeaderIcon(),
              const SizedBox(height: 20),

              Text(
                isClientMode ? 'Crear cuenta' : 'Registra tu Taller',
                style: const TextStyle(
                  fontFamily: 'Cormorant',
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E2A22),
                ),
              ),
              const SizedBox(height: 12),

              Text(
                isClientMode
                    ? 'Únete para descubrir los mejores sastres, pedir\nprendas a medida y seguir tus encargos.'
                    : 'Publica tus servicios, gestiona clientes, agenda\ncitas y controla pedidos a medida.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: textGrey, height: 1.5),
              ),
              const SizedBox(height: 32),

              RoleToggle(
                isClientMode: isClientMode,
                onChanged: (bool value) {
                  setState(() => isClientMode = value);
                },
              ),
              const SizedBox(height: 32),

              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: isClientMode ? _buildClientForm() : _buildTailorForm(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderIcon() {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: primaryGreen,
        borderRadius: BorderRadius.circular(16.0),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            isClientMode ? Icons.cut : Icons.storefront,
            color: Colors.white,
            size: 32,
          ),
          Positioned(
            bottom: -2,
            right: -2,
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: isClientMode
                    ? const Color(0xFF92AA97)
                    : const Color(0xFF3F7A50),
                shape: BoxShape.circle,
                border: Border.all(color: bgColor, width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // form cliente
  Widget _buildClientForm() {
    return Form(
      key: _clientFormKey,
      child: Column(
        children: [
          CustomTextField(
            controller: _clientNameController,
            label: 'NOMBRE COMPLETO',
            hint: 'Ej. Camila Morales',
            icon: Icons.badge_outlined,
            validator: (value) =>
                value == null || value.trim().isEmpty ? 'Requerido' : null,
          ),
          const SizedBox(height: 20),
          CustomTextField(
            controller: _clientEmailController,
            label: 'CORREO ELECTRÓNICO',
            hint: 'ejemplo@correo.com',
            icon: Icons.mail_outline,
            keyboardType: TextInputType.emailAddress,
            validator: (value) {
              if (value == null || value.trim().isEmpty) return 'Requerido';
              if (!value.contains('@')) return 'Correo inválido';
              return null;
            },
          ),
          const SizedBox(height: 20),
          CustomTextField(
            controller: _clientPhoneController,
            label: 'TELÉFONO MÓVIL (WHATSAPP)',
            hint: '+57 300 123 4567',
            icon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
            validator: (value) =>
                value == null || value.trim().isEmpty ? 'Requerido' : null,
          ),
          const SizedBox(height: 20),
          CustomTextField(
            controller: _clientCityController,
            label: 'CIUDAD O DIRECCIÓN',
            hint: 'Ej. Valledupar, Colombia',
            icon: Icons.location_on_outlined,
            validator: (value) =>
                value == null || value.trim().isEmpty ? 'Requerido' : null,
          ),
          const SizedBox(height: 20),
          CustomTextField(
            controller: _clientPasswordController,
            label: 'CREAR CONTRASEÑA',
            hint: 'Mínimo 8 caracteres',
            icon: Icons.lock_outline,
            obscureText: _obscurePassword,
            onToggleVisibility: () =>
                setState(() => _obscurePassword = !_obscurePassword),
            validator: (value) => value == null || value.length < 8
                ? 'Mínimo 8 caracteres'
                : null,
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Checkbox(
                value: _acceptTerms,
                activeColor: primaryGreen,
                onChanged: (val) => setState(() => _acceptTerms = val ?? false),
              ),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: const TextStyle(
                      color: Color(0xFF6E776C),
                      fontSize: 13,
                    ),
                    children: [
                      const TextSpan(text: 'Acepto los '),
                      TextSpan(
                        text: 'Términos del Servicio',
                        style: TextStyle(
                          color: primaryGreen,
                          decoration: TextDecoration.underline,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const TextSpan(text: ' y la '),
                      TextSpan(
                        text: 'Política de Privacidad',
                        style: TextStyle(
                          color: primaryGreen,
                          decoration: TextDecoration.underline,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const TextSpan(text: '.'),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            text: _isLoading ? 'CREANDO CUENTA...' : 'REGISTRARME COMO CLIENTE',
            onPressed: _isLoading
                ? () {}
                : () async {
                    if (!_clientFormKey.currentState!.validate()) return;
                    if (!_acceptTerms) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Debes aceptar los términos y condiciones',
                          ),
                          backgroundColor: Color(0xFFB4483C),
                        ),
                      );
                      return;
                    }

                    final messenger = ScaffoldMessenger.of(context);
                    final navigator = Navigator.of(context);
                    setState(() => _isLoading = true);

                    try {
                      final response = await _authService.signUpClient(
                        email: _clientEmailController.text,
                        password: _clientPasswordController.text,
                        fullName: _clientNameController.text,
                        phone: _clientPhoneController.text,
                        city: _clientCityController.text,
                      );

                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text(
                            '¡Cuenta de cliente creada exitosamente!',
                          ),
                          backgroundColor: Color(0xFF3F7A50),
                        ),
                      );

                      _continuarTrasRegistro(navigator, response);
                    } catch (error) {
                      final errorMsg = AuthService.getReadableErrorMessage(
                        error,
                      );
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(errorMsg),
                          backgroundColor: const Color(0xFFB4483C),
                        ),
                      );
                    } finally {
                      if (mounted) {
                        setState(() => _isLoading = false);
                      }
                    }
                  },
          ),
          _buildFooterLogin(),
        ],
      ),
    );
  }

  Widget _buildTailorForm() {
    return Form(
      key: _tailorFormKey,
      child: Column(
        children: [
          CustomTextField(
            controller: _tailorNameController,
            label: 'NOMBRE DEL MAESTRO / SASTRE',
            hint: 'Ej. Manuel Antonio Gómez',
            icon: Icons.person_outline,
            validator: (value) =>
                value == null || value.trim().isEmpty ? 'Requerido' : null,
          ),
          const SizedBox(height: 20),
          CustomTextField(
            controller: _tailorTallerNameController,
            label: 'NOMBRE DEL TALLER O SASTRERÍA',
            hint: 'Ej. El Taller de Don Manuel',
            icon: Icons.storefront_outlined,
            validator: (value) =>
                value == null || value.trim().isEmpty ? 'Requerido' : null,
          ),
          const SizedBox(height: 20),

          SpecialtyDropdown(
            value: _selectedSpecialty,
            onChanged: (String? val) {
              setState(() => _selectedSpecialty = val);
            },
          ),
          const SizedBox(height: 20),

          TypeAheadField<Map<String, dynamic>>(
            controller: _tailorAddressController,
            debounceDuration: const Duration(milliseconds: 500),
            builder: (context, controller, focusNode) {
              return TextFormField(
                controller: controller,
                focusNode: focusNode,
                onChanged: (_) {
                  _tailorLatitude = null;
                  _tailorLongitude = null;
                },
                decoration: InputDecoration(
                  labelText: 'DIRECCIÓN DEL LOCAL / TALLER',
                  hintText: 'Ej. Calle 12 # 8-45, Valledupar',
                  prefixIcon: const Icon(
                    Icons.location_on_outlined,
                    color: Color(0xFF6E776C),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Requerido';
                  }

                  if (_tailorLatitude == null || _tailorLongitude == null) {
                    return 'Selecciona una dirección válida de la lista';
                  }

                  return null;
                },
              );
            },

            suggestionsCallback: (search) async {
              if (search.trim().length < 3) return [];

              return await AddressService.buscarDireccionesOSM(search);
            },

            itemBuilder: (context, suggestion) {
              return ListTile(
                leading: const Icon(
                  Icons.location_on,
                  color: Color(0xFF314C3B),
                ),
                title: Text(
                  suggestion['direccion']?.toString() ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14),
                ),
              );
            },

            onSelected: (suggestion) {
              setState(() {
                _tailorAddressController.text =
                    suggestion['direccion']?.toString() ?? '';

                _tailorLatitude = (suggestion['lat'] as num).toDouble();

                _tailorLongitude = (suggestion['lng'] as num).toDouble();
              });
            },

            emptyBuilder: (context) => const Padding(
              padding: EdgeInsets.all(12),
              child: Text('No se encontraron direcciones'),
            ),
          ),
          const SizedBox(height: 20),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: CustomTextField(
                  controller: _tailorPhoneController,
                  label: 'WHATSAPP TALLER',
                  hint: '+57 300 123 4567',
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Requerido'
                      : null,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: CustomTextField(
                  controller: _tailorExperienceController,
                  label: 'AÑOS EXPERIENCIA',
                  hint: 'Ej. 15',
                  icon: Icons.workspace_premium_outlined,
                  keyboardType: TextInputType.number,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Requerido'
                      : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          CustomTextField(
            controller: _tailorEmailController,
            label: 'CORREO ELECTRÓNICO',
            hint: 'contacto@sasteriadonmanuel.com',
            icon: Icons.alternate_email,
            keyboardType: TextInputType.emailAddress,
            validator: (value) {
              if (value == null || value.trim().isEmpty) return 'Requerido';
              if (!value.contains('@')) return 'Correo inválido';
              return null;
            },
          ),
          const SizedBox(height: 20),
          CustomTextField(
            controller: _tailorPasswordController,
            label: 'CONTRASEÑA',
            hint: 'Mínimo 8 caracteres',
            icon: Icons.lock_outline,
            obscureText: _obscurePassword,
            onToggleVisibility: () =>
                setState(() => _obscurePassword = !_obscurePassword),
            validator: (value) => value == null || value.length < 8
                ? 'Mínimo 8 caracteres'
                : null,
          ),
          const SizedBox(height: 32),
          PrimaryButton(
            text: _isLoading ? 'REGISTRANDO TALLER...' : 'REGISTRAR MI TALLER',
            onPressed: _isLoading
                ? () {}
                : () async {
                    if (!_tailorFormKey.currentState!.validate()) return;
                    if (_selectedSpecialty == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Por favor selecciona una especialidad',
                          ),
                          backgroundColor: Color(0xFFB4483C),
                        ),
                      );
                      return;
                    }
                    if (_tailorLatitude == null || _tailorLongitude == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Por favor selecciona una dirección válida de la lista sugerida por Google',
                          ),
                          backgroundColor: Color(0xFFB4483C),
                        ),
                      );
                      return;
                    }

                    final messenger = ScaffoldMessenger.of(context);
                    final navigator = Navigator.of(context);
                    setState(() => _isLoading = true);

                    try {
                      final yearsExp =
                          int.tryParse(
                            _tailorExperienceController.text.trim(),
                          ) ??
                          0;

                      final response = await _authService.signUpTailor(
                        email: _tailorEmailController.text,
                        password: _tailorPasswordController.text,
                        fullName: _tailorNameController.text,
                        tallerName: _tailorTallerNameController.text,
                        specialty: _selectedSpecialty!,
                        address: _tailorAddressController.text,
                        phone: _tailorPhoneController.text,
                        yearsExperience: yearsExp,
                        latitude: _tailorLatitude,
                        longitude: _tailorLongitude,
                      );

                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text(
                            '¡Taller y cuenta creados exitosamente!',
                          ),
                          backgroundColor: Color(0xFF3F7A50),
                        ),
                      );

                      _continuarTrasRegistro(navigator, response);
                    } catch (error) {
                      final errorMsg = AuthService.getReadableErrorMessage(
                        error,
                      );
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(errorMsg),
                          backgroundColor: const Color(0xFFB4483C),
                        ),
                      );
                    } finally {
                      if (mounted) {
                        setState(() => _isLoading = false);
                      }
                    }
                  },
          ),
          _buildFooterLogin(),
        ],
      ),
    );
  }

  Widget _buildFooterLogin() {
    return Padding(
      padding: const EdgeInsets.only(top: 32.0, bottom: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            '¿Ya tienes una cuenta registrada? ',
            style: TextStyle(color: Color(0xFF6E776C), fontSize: 14),
          ),
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Text(
              'Inicia sesión',
              style: TextStyle(
                color: Color(0xFF314C3B),
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
