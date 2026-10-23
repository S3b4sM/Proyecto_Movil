import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Vista de Perfil del Cliente para Modistapp.
///
/// Gestiona la información del usuario autenticado, métricas clave
/// (pedidos activos, medidas anatómicas, talleres asociados) y acciones completas
/// de cuenta (edición de perfil, CRUD de medidas, gestión de direcciones, soporte y cierre de sesión).
class ClientProfileView extends StatefulWidget {
  const ClientProfileView({super.key});

  @override
  State<ClientProfileView> createState() => _ClientProfileViewState();
}

class _ClientProfileViewState extends State<ClientProfileView> {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Paleta de colores oficial Modistapp
  static const Color primaryGreen = Color(0xFF1A4331);
  static const Color backgroundColor = Color(0xFFF8FAFC);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGrey = Color(0xFF64748B);
  static const Color textLightGrey = Color(0xFF94A3B8);
  static const Color borderColor = Color(0xFFE2E8F0);

  bool _isLoading = true;
  bool _isLoggingOut = false;
  bool _isUploadingAvatar = false;
  bool _notificationsEnabled = true;

  String _fullName = '';
  String _email = '';
  String _phone = '';
  String _city = '';
  String? _avatarUrl;

  int _activeOrdersCount = 0;
  int _measuresCount = 0;
  int _workshopsCount = 0;

  List<Map<String, dynamic>> _addresses = [];

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  /// Capitaliza correctamente las palabras del nombre (ej: "carmen lineth" -> "Carmen Lineth")
  String _capitalizeWords(String input) {
    if (input.trim().isEmpty) return input;
    return input
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .map((word) => '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}')
        .join(' ');
  }

  /// Obtiene las iniciales del nombre para el avatar en caso de no tener foto
  String _getInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  /// Consulta la tabla `profiles`, `pedidos` y `medidas_clientes` en Supabase
  Future<void> _loadProfileData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    final user = _supabase.auth.currentUser;

    if (user != null) {
      _email = user.email ?? '';

      // 1. Valores base desde los metadatos de autenticación
      final metaName = user.userMetadata?['full_name'] as String?;
      final metaPhone = user.userMetadata?['phone'] as String?;
      final metaCity = user.userMetadata?['city'] as String?;
      final metaAvatar = user.userMetadata?['avatar_url'] as String?;

      if (metaName != null && metaName.trim().isNotEmpty) {
        _fullName = _capitalizeWords(metaName);
      }
      if (metaPhone != null && metaPhone.trim().isNotEmpty) {
        _phone = metaPhone.trim();
      }
      if (metaCity != null && metaCity.trim().isNotEmpty) {
        _city = metaCity.trim();
      }
      if (metaAvatar != null && metaAvatar.trim().isNotEmpty) {
        _avatarUrl = metaAvatar.trim();
      }

      // Cargar direcciones guardadas desde metadata
      final metaDirecciones = user.userMetadata?['direcciones'];
      if (metaDirecciones is List && metaDirecciones.isNotEmpty) {
        _addresses = List<Map<String, dynamic>>.from(
          metaDirecciones.map((e) => Map<String, dynamic>.from(e as Map)),
        );
      } else {
        // Inicializar con dirección inicial
        final metaDir = user.userMetadata?['direccion'] as String?;
        if (metaDir != null && metaDir.isNotEmpty) {
          _addresses = [
            {
              'id': '1',
              'titulo': 'Dirección Principal',
              'direccion': metaDir,
              'ciudad': _city.isNotEmpty ? _city : 'Bogotá',
              'barrio': user.userMetadata?['barrio'] ?? '',
              'notas': user.userMetadata?['notas_entrega'] ?? '',
              'es_principal': true,
            }
          ];
        } else {
          _addresses = [
            {
              'id': '1',
              'titulo': 'Dirección Principal',
              'direccion': 'Calle 100 #15-20, Apto 402',
              'ciudad': _city.isNotEmpty ? _city : 'Bogotá',
              'barrio': 'Chicó',
              'notas': 'Dejar en recepción con portería',
              'es_principal': true,
            }
          ];
        }
      }

      // 2. Obtener perfil desde la tabla 'profiles' respetando columnas reales:
      // (id, full_name, email, phone, city, created_at)
      try {
        final profileRes = await _supabase
            .from('profiles')
            .select('id, full_name, email, phone, city')
            .eq('id', user.id)
            .maybeSingle();

        if (profileRes != null) {
          final dbName = profileRes['full_name'];
          if (dbName != null && dbName.toString().trim().isNotEmpty) {
            _fullName = _capitalizeWords(dbName.toString());
          }

          final dbPhone = profileRes['phone'];
          if (dbPhone != null && dbPhone.toString().trim().isNotEmpty) {
            _phone = dbPhone.toString().trim();
          }

          final dbCity = profileRes['city'];
          if (dbCity != null && dbCity.toString().trim().isNotEmpty) {
            _city = dbCity.toString().trim();
          }
        }
      } catch (e) {
        debugPrint('Error al consultar profiles: $e');
      }

      if (_fullName.isEmpty) {
        _fullName = 'Cliente Modistapp';
      }

      // 3. Contar pedidos activos (estado != 'Entregado')
      try {
        final ordersRes = await _supabase
            .from('pedidos')
            .select('id')
            .eq('cliente_id', user.id)
            .neq('estado', 'Entregado');
        _activeOrdersCount = (ordersRes as List).length;
      } catch (e) {
        debugPrint('Error al consultar pedidos activos: $e');
      }

      // 4. Contar medidas anatómicas del cliente
      try {
        final measuresRes = await _supabase
            .from('medidas_clientes')
            .select('id')
            .eq('cliente_id', user.id);
        _measuresCount = (measuresRes as List).length;
      } catch (e) {
        debugPrint('Error al consultar medidas_clientes: $e');
      }

      // 5. Contar talleres disponibles
      try {
        final workshopsRes = await _supabase
            .from('talleres')
            .select('id');
        _workshopsCount = (workshopsRes as List).length;
      } catch (e) {
        debugPrint('Error al consultar talleres: $e');
      }
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  /// Cierra la sesión activa en Supabase tras confirmación y redirige a Login
  Future<void> _handleSignOut() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Cerrar sesión',
          style: TextStyle(
            color: textDark,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        content: const Text(
          '¿Estás seguro de que deseas salir de tu cuenta de Modistapp?',
          style: TextStyle(color: textGrey, fontSize: 14),
        ),
        actionsPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar', style: TextStyle(color: textGrey, fontWeight: FontWeight.w600)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade400,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Cerrar sesión',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      setState(() => _isLoggingOut = true);
      try {
        await _supabase.auth.signOut();
        if (mounted) {
          Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error al cerrar sesión: $e'),
              backgroundColor: Colors.red.shade400,
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isLoggingOut = false);
        }
      }
    }
  }

  // ===========================================================================
  // 1. EDITAR CUENTA (CORREGIDO CON VALIDACIÓN DE ESQUEMA Y RLS)
  // ===========================================================================
  void _showEditProfileModal(BuildContext context) {
    final messenger = ScaffoldMessenger.of(context);
    final nameController = TextEditingController(text: _fullName);
    final phoneController = TextEditingController(text: _phone);
    final cityController = TextEditingController(text: _city);
    final formKey = GlobalKey<FormState>();
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.85,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Indicador superior para arrastrar
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Contenido desplazable
              Flexible(
                child: StatefulBuilder(
                  builder: (modalCtx, setModalState) {
                    return SingleChildScrollView(
                      padding: EdgeInsets.only(
                        left: 20,
                        right: 20,
                        bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
                      ),
                      child: Form(
                          key: formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Editar Cuenta',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: textDark,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Actualiza tu nombre y número de contacto para tus pedidos.',
                                style: TextStyle(fontSize: 13, color: textGrey),
                              ),
                              const SizedBox(height: 20),

                              // Campo: Nombre completo
                              const Text(
                                'Nombre Completo',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textDark),
                              ),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: nameController,
                                decoration: InputDecoration(
                                  hintText: 'Ej: Carmen Lineth Moreno Zapata',
                                  prefixIcon: const Icon(Icons.person_outline, color: primaryGreen, size: 20),
                                  filled: true,
                                  fillColor: backgroundColor,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: borderColor),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: borderColor),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: primaryGreen, width: 1.5),
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Por favor ingresa tu nombre completo';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 16),

                              // Campo: Teléfono
                              const Text(
                                'Teléfono / Celular',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textDark),
                              ),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: phoneController,
                                keyboardType: TextInputType.phone,
                                decoration: InputDecoration(
                                  hintText: 'Ej: +57 300 123 4567',
                                  prefixIcon: const Icon(Icons.phone_outlined, color: primaryGreen, size: 20),
                                  filled: true,
                                  fillColor: backgroundColor,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: borderColor),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: borderColor),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: primaryGreen, width: 1.5),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Campo: Ciudad
                              const Text(
                                'Ciudad',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textDark),
                              ),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: cityController,
                                decoration: InputDecoration(
                                  hintText: 'Ej: Bogotá, Medellín, Cali',
                                  prefixIcon: const Icon(Icons.location_city_outlined, color: primaryGreen, size: 20),
                                  filled: true,
                                  fillColor: backgroundColor,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: borderColor),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: borderColor),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: primaryGreen, width: 1.5),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 26),

                              // Botón Guardar Cambios
                              SizedBox(
                                width: double.infinity,
                                height: 50,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: primaryGreen,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onPressed: isSaving
                                      ? null
                                      : () async {
                                          if (!formKey.currentState!.validate()) return;
                                          setModalState(() => isSaving = true);

                                          final user = _supabase.auth.currentUser;
                                          final newName = _capitalizeWords(nameController.text);
                                          final newPhone = phoneController.text.trim();
                                          final newCity = cityController.text.trim();

                                          if (user != null) {
                                            try {
                                              // 1. Actualizar tabla profiles usando estrictamente sus columnas
                                              // (id, full_name, phone, city) y la cláusula .eq('id', user.id) para RLS.
                                              await _supabase.from('profiles').update({
                                                'full_name': newName,
                                                'phone': newPhone,
                                                if (newCity.isNotEmpty) 'city': newCity,
                                              }).eq('id', user.id);

                                              // 2. Actualizar metadatos de autenticación de Supabase
                                              await _supabase.auth.updateUser(
                                                UserAttributes(
                                                  data: {
                                                    'full_name': newName,
                                                    'phone': newPhone,
                                                    'city': newCity,
                                                  },
                                                ),
                                              );

                                              if (mounted) {
                                                setState(() {
                                                  _fullName = newName;
                                                  _phone = newPhone;
                                                  _city = newCity;
                                                });
                                              }

                                              if (sheetContext.mounted) {
                                                Navigator.pop(sheetContext);
                                              }

                                              messenger.showSnackBar(
                                                const SnackBar(
                                                  content: Text('Perfil actualizado exitosamente.'),
                                                  backgroundColor: primaryGreen,
                                                ),
                                              );
                                            } catch (e) {
                                              setModalState(() => isSaving = false);
                                              messenger.showSnackBar(
                                                SnackBar(
                                                  content: Text('Error al guardar cambios: $e'),
                                                  backgroundColor: Colors.red.shade400,
                                                ),
                                              );
                                            }
                                          }
                                        },
                                  child: isSaving
                                      ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Text(
                                          'Guardar Cambios',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      );
    }

  // ===========================================================================
  // 2. GESTIÓN COMPLETA DE "MIS MEDIDAS" (CRUD EN medidas_clientes)
  // ===========================================================================

  /// Consulta la tabla `medidas_clientes` para el cliente logueado
  Future<List<Map<String, dynamic>>> _fetchClientMeasures() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return [];
    try {
      final res = await _supabase
          .from('medidas_clientes')
          .select('id, cliente_id, datos_medidas, created_at, updated_at')
          .eq('cliente_id', user.id)
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(res as List);
    } catch (e) {
      debugPrint('Error obteniendo medidas: $e');
      return [];
    }
  }

  /// Modal de gestión de fichas anatómicas (Mis Medidas) con altura controlada y scroll
  void _showMeasuresModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.85,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Indicador superior para arrastrar
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Encabezado de la hoja
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: primaryGreen.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.straighten_rounded, color: primaryGreen, size: 24),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mis Medidas Anatómicas',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: textDark,
                            ),
                          ),
                          Text(
                            'Fichas para confección a medida',
                            style: TextStyle(fontSize: 13, color: textGrey),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Añadir Ficha',
                      icon: const Icon(Icons.add_circle, color: primaryGreen, size: 28),
                      onPressed: () {
                        _showAddOrEditMeasureModal(sheetContext, onSaved: () {
                          if (mounted) setState(() {});
                        });
                      },
                    ),
                  ],
                ),
              ),
              const Divider(color: borderColor, height: 16),
              // Contenido desplazable
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.only(
                    left: 20,
                    right: 20,
                    bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
                  ),
                  child: FutureBuilder<List<Map<String, dynamic>>>(
                    future: _fetchClientMeasures(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Center(
                            child: CircularProgressIndicator(color: primaryGreen),
                          ),
                        );
                      }

                      final measures = snapshot.data ?? [];

                      if (measures.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: primaryGreen.withValues(alpha: 0.08),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.straighten, size: 48, color: primaryGreen),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Aún no tienes fichas registradas',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 17,
                                  color: textDark,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Registra tus medidas personales o las de tus prendas favoritas para que cualquier taller confeccione con precisión.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 13, color: textGrey, height: 1.4),
                              ),
                              const SizedBox(height: 24),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primaryGreen,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                icon: const Icon(Icons.add, color: Colors.white, size: 20),
                                label: const Text(
                                  'Añadir Ficha de Medidas',
                                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 15),
                                ),
                                onPressed: () {
                                  _showAddOrEditMeasureModal(sheetContext, onSaved: () {
                                    if (mounted) setState(() {});
                                  });
                                },
                              ),
                            ],
                          ),
                        );
                      }

                      return Column(
                        children: measures.map((item) {
                          final id = item['id'].toString();
                          final rawData = item['datos_medidas'];
                          final Map<String, dynamic> datos =
                              rawData is Map ? Map<String, dynamic>.from(rawData) : <String, dynamic>{};

                          final nombreFicha = datos['nombre_ficha'] ?? datos['nombre'] ?? 'Ficha de Medidas';
                          final fecha = item['created_at'] != null
                              ? item['created_at'].toString().split('T').first
                              : 'Reciente';

                          final notas = datos['notas']?.toString() ?? '';

                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: backgroundColor,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: borderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Row(
                                        children: [
                                          Text(
                                            nombreFicha,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                              color: textDark,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: primaryGreen.withValues(alpha: 0.1),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              fecha,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: primaryGreen,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    // Acciones: Editar y Eliminar
                                    Row(
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.edit_outlined, size: 20, color: primaryGreen),
                                          constraints: const BoxConstraints(),
                                          padding: const EdgeInsets.all(4),
                                          onPressed: () {
                                            _showAddOrEditMeasureModal(
                                              sheetContext,
                                              existingMeasure: item,
                                              onSaved: () {
                                                if (mounted) setState(() {});
                                              },
                                            );
                                          },
                                        ),
                                        const SizedBox(width: 8),
                                        IconButton(
                                          icon: Icon(Icons.delete_outline_rounded, size: 20, color: Colors.red.shade400),
                                          constraints: const BoxConstraints(),
                                          padding: const EdgeInsets.all(4),
                                          onPressed: () {
                                            _confirmDeleteMeasure(sheetContext, id);
                                          },
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    if (datos['pecho'] != null && datos['pecho'].toString().isNotEmpty)
                                      _buildMeasureChip('Pecho', '${datos['pecho']} cm'),
                                    if (datos['cintura'] != null && datos['cintura'].toString().isNotEmpty)
                                      _buildMeasureChip('Cintura', '${datos['cintura']} cm'),
                                    if (datos['cadera'] != null && datos['cadera'].toString().isNotEmpty)
                                      _buildMeasureChip('Cadera', '${datos['cadera']} cm'),
                                    if (datos['largo_manga'] != null && datos['largo_manga'].toString().isNotEmpty)
                                      _buildMeasureChip('Manga', '${datos['largo_manga']} cm'),
                                    if (datos['hombros'] != null && datos['hombros'].toString().isNotEmpty)
                                      _buildMeasureChip('Hombros', '${datos['hombros']} cm'),
                                  ],
                                ),
                                if (notas.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Icon(Icons.notes_rounded, size: 16, color: textLightGrey),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          notas,
                                          style: const TextStyle(fontSize: 12, color: textGrey, fontStyle: FontStyle.italic),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Formulario modal para Añadir o Editar Ficha de Medidas (JSONB en `datos_medidas`)
  void _showAddOrEditMeasureModal(
    BuildContext parentContext, {
    Map<String, dynamic>? existingMeasure,
    VoidCallback? onSaved,
  }) {
    final messenger = ScaffoldMessenger.of(parentContext);
    final isEditing = existingMeasure != null;
    final Map<String, dynamic> initialData = isEditing && existingMeasure['datos_medidas'] is Map
        ? Map<String, dynamic>.from(existingMeasure['datos_medidas'])
        : {};

    final nombreController = TextEditingController(text: initialData['nombre_ficha'] ?? initialData['nombre'] ?? '');
    final pechoController = TextEditingController(text: initialData['pecho']?.toString() ?? '');
    final cinturaController = TextEditingController(text: initialData['cintura']?.toString() ?? '');
    final caderaController = TextEditingController(text: initialData['cadera']?.toString() ?? '');
    final mangaController = TextEditingController(text: initialData['largo_manga']?.toString() ?? '');
    final hombrosController = TextEditingController(text: initialData['hombros']?.toString() ?? '');
    final notasController = TextEditingController(text: initialData['notas']?.toString() ?? '');

    final formKey = GlobalKey<FormState>();
    bool isSaving = false;

    showModalBottomSheet(
      context: parentContext,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(modalCtx).size.height * 0.85,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Indicador superior para arrastrar
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Contenido desplazable
              Flexible(
                child: StatefulBuilder(
                  builder: (context, setModalState) {
                    return SingleChildScrollView(
                      padding: EdgeInsets.only(
                        left: 20,
                        right: 20,
                        bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
                      ),
                      child: Form(
                          key: formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isEditing ? 'Editar Ficha de Medidas' : 'Nueva Ficha de Medidas',
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textDark),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Ingresa tus dimensiones corporales en centímetros para confecciones a la medida.',
                                style: TextStyle(fontSize: 13, color: textGrey),
                              ),
                              const SizedBox(height: 20),

                              // Nombre de la ficha
                              const Text('Nombre de la Ficha', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textDark)),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: nombreController,
                                decoration: InputDecoration(
                                  hintText: 'Ej: Medidas Personales, Traje Formal, Camisa',
                                  filled: true,
                                  fillColor: backgroundColor,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: primaryGreen, width: 1.5)),
                                ),
                                validator: (v) => v == null || v.trim().isEmpty ? 'Ingresa un nombre para la ficha' : null,
                              ),
                              const SizedBox(height: 16),

                              // Pecho y Cintura
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Busto / Pecho (cm)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textDark)),
                                        const SizedBox(height: 6),
                                        TextFormField(
                                          controller: pechoController,
                                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                          decoration: InputDecoration(
                                            hintText: 'Ej: 96',
                                            filled: true,
                                            fillColor: backgroundColor,
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: primaryGreen, width: 1.5)),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Cintura (cm)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textDark)),
                                        const SizedBox(height: 6),
                                        TextFormField(
                                          controller: cinturaController,
                                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                          decoration: InputDecoration(
                                            hintText: 'Ej: 82',
                                            filled: true,
                                            fillColor: backgroundColor,
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: primaryGreen, width: 1.5)),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // Cadera y Largo de Manga
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Cadera (cm)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textDark)),
                                        const SizedBox(height: 6),
                                        TextFormField(
                                          controller: caderaController,
                                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                          decoration: InputDecoration(
                                            hintText: 'Ej: 102',
                                            filled: true,
                                            fillColor: backgroundColor,
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: primaryGreen, width: 1.5)),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Largo Manga (cm)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textDark)),
                                        const SizedBox(height: 6),
                                        TextFormField(
                                          controller: mangaController,
                                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                          decoration: InputDecoration(
                                            hintText: 'Ej: 62',
                                            filled: true,
                                            fillColor: backgroundColor,
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: primaryGreen, width: 1.5)),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // Hombros
                              const Text('Hombros / Espalda (cm)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textDark)),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: hombrosController,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: InputDecoration(
                                  hintText: 'Ej: 44',
                                  filled: true,
                                  fillColor: backgroundColor,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: primaryGreen, width: 1.5)),
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Notas adicionales
                              const Text('Notas u Observaciones', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textDark)),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: notasController,
                                maxLines: 2,
                                decoration: InputDecoration(
                                  hintText: 'Ej: Prefiero corte entallado en pecho y holgado en cintura',
                                  filled: true,
                                  fillColor: backgroundColor,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: primaryGreen, width: 1.5)),
                                ),
                              ),
                              const SizedBox(height: 24),

                              // Botón Guardar
                              SizedBox(
                                width: double.infinity,
                                height: 50,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: primaryGreen,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  onPressed: isSaving
                                      ? null
                                      : () async {
                                          if (!formKey.currentState!.validate()) return;
                                          setModalState(() => isSaving = true);

                                          final user = _supabase.auth.currentUser;
                                          if (user == null) return;

                                          final Map<String, dynamic> payloadDatos = {
                                            'nombre_ficha': nombreController.text.trim(),
                                            if (pechoController.text.trim().isNotEmpty) 'pecho': pechoController.text.trim(),
                                            if (cinturaController.text.trim().isNotEmpty) 'cintura': cinturaController.text.trim(),
                                            if (caderaController.text.trim().isNotEmpty) 'cadera': caderaController.text.trim(),
                                            if (mangaController.text.trim().isNotEmpty) 'largo_manga': mangaController.text.trim(),
                                            if (hombrosController.text.trim().isNotEmpty) 'hombros': hombrosController.text.trim(),
                                            if (notasController.text.trim().isNotEmpty) 'notas': notasController.text.trim(),
                                          };

                                          try {
                                            if (isEditing) {
                                              final medidaId = existingMeasure['id'];
                                              await _supabase.from('medidas_clientes').update({
                                                'datos_medidas': payloadDatos,
                                                'updated_at': DateTime.now().toIso8601String(),
                                              }).eq('id', medidaId).eq('cliente_id', user.id);
                                            } else {
                                              await _supabase.from('medidas_clientes').insert({
                                                'cliente_id': user.id,
                                                'datos_medidas': payloadDatos,
                                                'created_at': DateTime.now().toIso8601String(),
                                                'updated_at': DateTime.now().toIso8601String(),
                                              });
                                            }

                                            // Actualizar contador en la vista principal
                                            await _loadProfileData();

                                            if (modalCtx.mounted) {
                                              Navigator.pop(modalCtx);
                                            }

                                            onSaved?.call();

                                            if (mounted) {
                                              messenger.showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    isEditing
                                                        ? 'Ficha de medidas actualizada con éxito'
                                                        : 'Ficha de medidas guardada correctamente',
                                                  ),
                                                  backgroundColor: primaryGreen,
                                                ),
                                              );
                                            }
                                          } catch (e) {
                                            setModalState(() => isSaving = false);
                                            if (mounted) {
                                              messenger.showSnackBar(
                                                SnackBar(
                                                  content: Text('Error al guardar medidas: $e'),
                                                  backgroundColor: Colors.red.shade400,
                                                ),
                                              );
                                            }
                                          }
                                        },
                                  child: isSaving
                                      ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                                        )
                                      : Text(
                                          isEditing ? 'Actualizar Ficha' : 'Guardar Ficha de Medidas',
                                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      );
    }

  /// Confirmación y borrado de ficha en `medidas_clientes`
  Future<void> _confirmDeleteMeasure(BuildContext parentContext, String measureId) async {
    final confirm = await showDialog<bool>(
      context: parentContext,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Eliminar Ficha de Medidas', style: TextStyle(fontWeight: FontWeight.bold, color: textDark, fontSize: 18)),
        content: const Text('¿Estás seguro de que deseas eliminar esta ficha? Esta acción no se puede deshacer.', style: TextStyle(color: textGrey, fontSize: 14)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancelar', style: TextStyle(color: textGrey, fontWeight: FontWeight.w600)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade400,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Eliminar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final user = _supabase.auth.currentUser;
      if (user == null) return;

      try {
        await _supabase
            .from('medidas_clientes')
            .delete()
            .eq('id', measureId)
            .eq('cliente_id', user.id);

        await _loadProfileData();

        if (mounted) {
          setState(() {});
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Ficha de medidas eliminada exitosamente'),
              backgroundColor: primaryGreen,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error al eliminar la ficha: $e'),
              backgroundColor: Colors.red.shade400,
            ),
          );
        }
      }
    }
  }

  // ===========================================================================
  // 3. GESTIÓN DE "MIS DIRECCIONES" (AÑADIR, EDITAR Y LISTAR)
  // ===========================================================================
  void _showAddressesModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (modalCtx, setSheetState) {
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(sheetContext).size.height * 0.85,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Indicador superior para arrastrar
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 12),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  // Encabezado
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: primaryGreen.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.location_on_outlined, color: primaryGreen, size: 24),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Mis Direcciones',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textDark),
                              ),
                              Text(
                                'Ubicaciones para entregas y recogidas',
                                style: TextStyle(fontSize: 13, color: textGrey),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Añadir Dirección',
                          icon: const Icon(Icons.add_circle, color: primaryGreen, size: 28),
                          onPressed: () {
                            _showAddOrEditAddressModal(sheetContext, onSaved: () {
                              setSheetState(() {});
                              if (mounted) setState(() {});
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                  const Divider(color: borderColor, height: 16),
                  // Contenido desplazable
                  Flexible(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.only(
                        left: 20,
                        right: 20,
                        bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
                      ),
                      child: _addresses.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 24),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      color: primaryGreen.withValues(alpha: 0.08),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.location_off_outlined, size: 48, color: primaryGreen),
                                  ),
                                  const SizedBox(height: 16),
                                  const Text(
                                    'No tienes direcciones guardadas',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: textDark),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Registra tu dirección de domicilio o lugar de trabajo para el envío de prendas terminadas.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 13, color: textGrey, height: 1.4),
                                  ),
                                  const SizedBox(height: 24),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: primaryGreen,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                    icon: const Icon(Icons.add, color: Colors.white, size: 20),
                                    label: const Text('Añadir Dirección', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                                    onPressed: () {
                                      _showAddOrEditAddressModal(sheetContext, onSaved: () {
                                        setSheetState(() {});
                                        if (mounted) setState(() {});
                                      });
                                    },
                                  ),
                                ],
                              ),
                            )
                          : Column(
                              children: _addresses.map((addr) {
                                final isDefault = addr['es_principal'] == true;

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: backgroundColor,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isDefault ? primaryGreen.withValues(alpha: 0.4) : borderColor,
                                      width: isDefault ? 1.5 : 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: isDefault ? primaryGreen.withValues(alpha: 0.1) : Colors.grey.shade100,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Icon(
                                          isDefault ? Icons.home_rounded : Icons.location_on_outlined,
                                          color: isDefault ? primaryGreen : textGrey,
                                          size: 22,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Text(
                                                  addr['titulo'] ?? 'Dirección',
                                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: textDark),
                                                ),
                                                if (isDefault) ...[
                                                  const SizedBox(width: 8),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                    decoration: BoxDecoration(
                                                      color: primaryGreen.withValues(alpha: 0.12),
                                                      borderRadius: BorderRadius.circular(4),
                                                    ),
                                                    child: const Text(
                                                      'Predeterminada',
                                                      style: TextStyle(fontSize: 10, color: primaryGreen, fontWeight: FontWeight.bold),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              addr['direccion'] ?? '',
                                              style: const TextStyle(fontSize: 13, color: textDark, fontWeight: FontWeight.w500),
                                            ),
                                            if (addr['barrio'] != null && addr['barrio'].toString().isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                '${addr['barrio']} - ${addr['ciudad'] ?? ''}',
                                                style: const TextStyle(fontSize: 12, color: textGrey),
                                              ),
                                            ],
                                            if (addr['notas'] != null && addr['notas'].toString().isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Text(
                                                'Nota: ${addr['notas']}',
                                                style: const TextStyle(fontSize: 12, color: textLightGrey, fontStyle: FontStyle.italic),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.edit_outlined, size: 20, color: primaryGreen),
                                        onPressed: () {
                                          _showAddOrEditAddressModal(
                                            sheetContext,
                                            existingAddress: addr,
                                            onSaved: () {
                                              setSheetState(() {});
                                              if (mounted) setState(() {});
                                            },
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Formulario modal para Añadir o Editar Dirección
  void _showAddOrEditAddressModal(
    BuildContext parentContext, {
    Map<String, dynamic>? existingAddress,
    VoidCallback? onSaved,
  }) {
    final messenger = ScaffoldMessenger.of(parentContext);
    final isEditing = existingAddress != null;
    final tituloController = TextEditingController(text: existingAddress?['titulo'] ?? 'Mi Domicilio');
    final dirController = TextEditingController(text: existingAddress?['direccion'] ?? '');
    final ciudadController = TextEditingController(text: existingAddress?['ciudad'] ?? (_city.isNotEmpty ? _city : 'Bogotá'));
    final barrioController = TextEditingController(text: existingAddress?['barrio'] ?? '');
    final notasController = TextEditingController(text: existingAddress?['notas'] ?? '');
    bool esPrincipal = existingAddress?['es_principal'] ?? (_addresses.isEmpty);

    final formKey = GlobalKey<FormState>();
    bool isSaving = false;

    showModalBottomSheet(
      context: parentContext,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(modalCtx).size.height * 0.85,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Indicador superior para arrastrar
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Contenido desplazable
              Flexible(
                child: StatefulBuilder(
                  builder: (context, setModalState) {
                    return SingleChildScrollView(
                      padding: EdgeInsets.only(
                        left: 20,
                        right: 20,
                        bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
                      ),
                      child: Form(
                          key: formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isEditing ? 'Editar Dirección' : 'Nueva Dirección de Entrega',
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textDark),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Ingresa los datos para entregas y recogidas de tus prendas.',
                                style: TextStyle(fontSize: 13, color: textGrey),
                              ),
                              const SizedBox(height: 20),

                              // Etiqueta
                              const Text('Etiqueta / Nombre de Ubicación', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textDark)),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: tituloController,
                                decoration: InputDecoration(
                                  hintText: 'Ej: Casa, Oficina, Taller',
                                  filled: true,
                                  fillColor: backgroundColor,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: primaryGreen, width: 1.5)),
                                ),
                                validator: (v) => v == null || v.trim().isEmpty ? 'Ingresa una etiqueta' : null,
                              ),
                              const SizedBox(height: 16),

                              // Dirección principal
                              const Text('Dirección (Calle, Carrera, Número, Apto)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textDark)),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: dirController,
                                decoration: InputDecoration(
                                  hintText: 'Ej: Calle 100 #15-20, Apto 402',
                                  filled: true,
                                  fillColor: backgroundColor,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: primaryGreen, width: 1.5)),
                                ),
                                validator: (v) => v == null || v.trim().isEmpty ? 'Por favor ingresa la dirección' : null,
                              ),
                              const SizedBox(height: 16),

                              // Ciudad y Barrio
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Ciudad', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textDark)),
                                        const SizedBox(height: 6),
                                        TextFormField(
                                          controller: ciudadController,
                                          decoration: InputDecoration(
                                            hintText: 'Ej: Bogotá',
                                            filled: true,
                                            fillColor: backgroundColor,
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: primaryGreen, width: 1.5)),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Barrio / Sector', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textDark)),
                                        const SizedBox(height: 6),
                                        TextFormField(
                                          controller: barrioController,
                                          decoration: InputDecoration(
                                            hintText: 'Ej: Chicó Norte',
                                            filled: true,
                                            fillColor: backgroundColor,
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: primaryGreen, width: 1.5)),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // Notas de entrega
                              const Text('Indicaciones adicionales de entrega', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textDark)),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: notasController,
                                maxLines: 2,
                                decoration: InputDecoration(
                                  hintText: 'Ej: Dejar en portería, timbre 402, llamar antes de llegar',
                                  filled: true,
                                  fillColor: backgroundColor,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: borderColor)),
                                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: primaryGreen, width: 1.5)),
                                ),
                              ),
                              const SizedBox(height: 14),

                              // Switch dirección principal
                              SwitchListTile.adaptive(
                                contentPadding: EdgeInsets.zero,
                                activeTrackColor: primaryGreen,
                                title: const Text('Establecer como dirección principal', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textDark)),
                                value: esPrincipal,
                                onChanged: (val) => setModalState(() => esPrincipal = val),
                              ),
                              const SizedBox(height: 20),

                              // Botón Guardar
                              SizedBox(
                                width: double.infinity,
                                height: 50,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: primaryGreen,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  onPressed: isSaving
                                      ? null
                                      : () async {
                                          if (!formKey.currentState!.validate()) return;
                                          setModalState(() => isSaving = true);

                                          final user = _supabase.auth.currentUser;
                                          if (user == null) return;

                                          final addressMap = {
                                            'id': existingAddress?['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
                                            'titulo': tituloController.text.trim(),
                                            'direccion': dirController.text.trim(),
                                            'ciudad': ciudadController.text.trim(),
                                            'barrio': barrioController.text.trim(),
                                            'notas': notasController.text.trim(),
                                            'es_principal': esPrincipal,
                                          };

                                          try {
                                            final updatedList = List<Map<String, dynamic>>.from(_addresses);
                                            if (esPrincipal) {
                                              for (final a in updatedList) {
                                                a['es_principal'] = false;
                                              }
                                            }

                                            if (isEditing) {
                                              final idx = updatedList.indexWhere((a) => a['id'] == existingAddress['id']);
                                              if (idx != -1) {
                                                updatedList[idx] = addressMap;
                                              }
                                            } else {
                                              updatedList.add(addressMap);
                                            }

                                            // Persistir en metadatos del usuario en Supabase
                                            await _supabase.auth.updateUser(
                                              UserAttributes(
                                                data: {
                                                  'direcciones': updatedList,
                                                  'direccion': addressMap['direccion'],
                                                  'city': addressMap['ciudad'],
                                                },
                                              ),
                                            );

                                            // Sincronizar ciudad en profiles
                                            if (ciudadController.text.trim().isNotEmpty) {
                                              try {
                                                await _supabase.from('profiles').update({
                                                  'city': ciudadController.text.trim(),
                                                }).eq('id', user.id);
                                              } catch (_) {}
                                            }

                                            if (mounted) {
                                              setState(() {
                                                _addresses = updatedList;
                                                _city = ciudadController.text.trim();
                                              });
                                            }

                                            if (modalCtx.mounted) {
                                              Navigator.pop(modalCtx);
                                            }

                                            onSaved?.call();

                                            if (mounted) {
                                              messenger.showSnackBar(
                                                const SnackBar(
                                                  content: Text('Dirección guardada exitosamente'),
                                                  backgroundColor: primaryGreen,
                                                ),
                                              );
                                            }
                                          } catch (e) {
                                            setModalState(() => isSaving = false);
                                            if (mounted) {
                                              messenger.showSnackBar(
                                                SnackBar(
                                                  content: Text('Error al guardar dirección: $e'),
                                                  backgroundColor: Colors.red.shade400,
                                                ),
                                              );
                                            }
                                          }
                                        },
                                  child: isSaving
                                      ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                                        )
                                      : const Text(
                                          'Guardar Dirección',
                                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      );
    }

  // ===========================================================================
  // 4. CENTRO DE AYUDA Y SOPORTE (CON SCROLL Y SIN OVERFLOW)
  // ===========================================================================
  void _showHelpCenterModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return FractionallySizedBox(
          heightFactor: 0.85,
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                const SizedBox(height: 12),
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Centro de Ayuda y Soporte',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: textDark),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Estamos aquí para asistirte con tus pedidos, medidas y comunicación con sastrerías.',
                          style: TextStyle(fontSize: 13, color: textGrey),
                        ),
                        const SizedBox(height: 20),

                        // WhatsApp
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF25D366).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.chat_bubble_outline_rounded, color: Color(0xFF25D366)),
                          ),
                          title: const Text('Atención Inmediata por WhatsApp', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: textDark)),
                          subtitle: const Text('Respuesta en menos de 15 minutos', style: TextStyle(fontSize: 12, color: textGrey)),
                          trailing: const Icon(Icons.chevron_right_rounded, color: textLightGrey),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Conectando con la línea de WhatsApp de Modistapp...')),
                            );
                          },
                        ),
                        const Divider(color: borderColor, height: 16),

                        // Correo
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: primaryGreen.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.email_outlined, color: primaryGreen),
                          ),
                          title: const Text('Correo de Soporte Oficial', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: textDark)),
                          subtitle: const Text('soporte@modistapp.com', style: TextStyle(fontSize: 12, color: textGrey)),
                          trailing: const Icon(Icons.chevron_right_rounded, color: textLightGrey),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Escríbenos a soporte@modistapp.com')),
                            );
                          },
                        ),
                        const Divider(color: borderColor, height: 16),

                        // Preguntas frecuentes
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade700.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(Icons.help_outline_rounded, color: Colors.amber.shade700),
                          ),
                          title: const Text('Preguntas Frecuentes (FAQ)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: textDark)),
                          subtitle: const Text('Tiempos de confección, garantías, arreglos y pagos', style: TextStyle(fontSize: 12, color: textGrey)),
                          trailing: const Icon(Icons.chevron_right_rounded, color: textLightGrey),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Abriendo guía de preguntas frecuentes...')),
                            );
                          },
                        ),
                        const Divider(color: borderColor, height: 16),

                        // Guía de medidas
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade700.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(Icons.menu_book_outlined, color: Colors.blue.shade700),
                          ),
                          title: const Text('Guía de Medidas Corporales', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: textDark)),
                          subtitle: const Text('Aprende cómo medirte con cinta métrica en casa', style: TextStyle(fontSize: 12, color: textGrey)),
                          trailing: const Icon(Icons.chevron_right_rounded, color: textLightGrey),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Cargando guía ilustrada de medidas corporales...')),
                            );
                          },
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Selector elegante para actualizar foto de perfil desde Cámara o Galería
  void _showAvatarPickerBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Foto de Perfil',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: textDark,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Elige el origen de tu nueva imagen de perfil:',
                style: TextStyle(fontSize: 13, color: textGrey),
              ),
              const SizedBox(height: 20),

              // 1. Cámara
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                tileColor: backgroundColor,
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: primaryGreen.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.camera_alt_outlined, color: primaryGreen, size: 22),
                ),
                title: const Text(
                  'Tomar foto con la cámara',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textDark),
                ),
                trailing: const Icon(Icons.chevron_right_rounded, color: textLightGrey),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickAndUploadAvatar(ImageSource.camera);
                },
              ),
              const SizedBox(height: 10),

              // 2. Galería
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                tileColor: backgroundColor,
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: primaryGreen.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.photo_library_outlined, color: primaryGreen, size: 22),
                ),
                title: const Text(
                  'Elegir de la galería',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textDark),
                ),
                trailing: const Icon(Icons.chevron_right_rounded, color: textLightGrey),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickAndUploadAvatar(ImageSource.gallery);
                },
              ),

              // 3. Eliminar foto (si existe)
              if (_avatarUrl != null && _avatarUrl!.isNotEmpty) ...[
                const SizedBox(height: 10),
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  tileColor: Colors.red.shade50.withValues(alpha: 0.6),
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.red.shade100,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.delete_outline_rounded, color: Colors.red.shade600, size: 22),
                  ),
                  title: Text(
                    'Eliminar foto actual',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.red.shade600),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _removeAvatar();
                  },
                ),
              ],
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  /// Selecciona imagen desde Cámara o Galería y la sube al bucket 'avatars' de Supabase Storage
  Future<void> _pickAndUploadAvatar(ImageSource source) async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    final picker = ImagePicker();
    try {
      final XFile? image = await picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );

      if (image == null) return; // Usuario canceló la selección

      setState(() => _isUploadingAvatar = true);

      final Uint8List imageBytes = await image.readAsBytes();
      final fileExt = image.name.split('.').last.toLowerCase();
      final extension = (fileExt == 'png' || fileExt == 'jpeg' || fileExt == 'jpg') ? fileExt : 'jpg';
      final mimeType = extension == 'png' ? 'image/png' : 'image/jpeg';

      // Nombre único con timestamp para evitar problemas de caché en navegadores y móviles
      final fileName = '${user.id}_${DateTime.now().millisecondsSinceEpoch}.$extension';

      // 1. Subir la imagen en binario al bucket 'avatars' de Supabase Storage
      await _supabase.storage.from('avatars').uploadBinary(
            fileName,
            imageBytes,
            fileOptions: FileOptions(
              contentType: mimeType,
              upsert: true,
            ),
          );

      // 2. Obtener URL pública directa
      final publicUrl = _supabase.storage.from('avatars').getPublicUrl(fileName);

      // 3. Actualizar la columna avatar_url en la tabla profiles
      try {
        await _supabase.from('profiles').update({
          'avatar_url': publicUrl,
        }).eq('id', user.id);
      } catch (e) {
        debugPrint('Nota: tabla profiles sin columna avatar_url o falló update: $e');
      }

      // 4. Actualizar metadatos de autenticación para persistencia segura
      await _supabase.auth.updateUser(
        UserAttributes(data: {'avatar_url': publicUrl}),
      );

      if (mounted) {
        setState(() {
          _avatarUrl = publicUrl;
          _isUploadingAvatar = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Foto de perfil actualizada correctamente'),
            backgroundColor: primaryGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploadingAvatar = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al subir la imagen: $e'),
            backgroundColor: Colors.red.shade400,
          ),
        );
      }
    }
  }

  /// Elimina la foto de perfil del usuario
  Future<void> _removeAvatar() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    setState(() => _isUploadingAvatar = true);
    try {
      try {
        await _supabase.from('profiles').update({
          'avatar_url': null,
        }).eq('id', user.id);
      } catch (_) {}

      await _supabase.auth.updateUser(
        UserAttributes(data: {'avatar_url': null}),
      );

      if (mounted) {
        setState(() {
          _avatarUrl = null;
          _isUploadingAvatar = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Foto de perfil eliminada'),
            backgroundColor: primaryGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploadingAvatar = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al eliminar la foto: $e'),
            backgroundColor: Colors.red.shade400,
          ),
        );
      }
    }
  }

  // ===========================================================================
  // CONSTRUCCIÓN DE LA VISTA PRINCIPAL
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: backgroundColor,
        body: Center(
          child: CircularProgressIndicator(color: primaryGreen),
        ),
      );
    }

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: const Text(
          'Mi Perfil',
          style: TextStyle(
            color: textDark,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
      ),
      body: RefreshIndicator(
        color: primaryGreen,
        backgroundColor: Colors.white,
        onRefresh: _loadProfileData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 1. HEADER ESTILIZADO (Avatar, Nombre, Correo, Chip)
              Center(
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _isUploadingAvatar ? null : () => _showAvatarPickerBottomSheet(context),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: primaryGreen, width: 2.5),
                              boxShadow: [
                                BoxShadow(
                                  color: primaryGreen.withValues(alpha: 0.12),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: CircleAvatar(
                              radius: 46,
                              backgroundColor: const Color(0xFFE2E8F0),
                              child: _isUploadingAvatar
                                  ? const SizedBox(
                                      width: 32,
                                      height: 32,
                                      child: CircularProgressIndicator(
                                        color: primaryGreen,
                                        strokeWidth: 3,
                                      ),
                                    )
                                  : _avatarUrl != null && _avatarUrl!.isNotEmpty
                                      ? ClipOval(
                                          child: Image.network(
                                            _avatarUrl!,
                                            width: 92,
                                            height: 92,
                                            fit: BoxFit.cover,
                                            loadingBuilder: (context, child, loadingProgress) {
                                              if (loadingProgress == null) return child;
                                              return const Center(
                                                child: SizedBox(
                                                  width: 24,
                                                  height: 24,
                                                  child: CircularProgressIndicator(
                                                    color: primaryGreen,
                                                    strokeWidth: 2,
                                                  ),
                                                ),
                                              );
                                            },
                                            errorBuilder: (_, _, _) => Text(
                                              _getInitials(_fullName),
                                              style: const TextStyle(
                                                fontSize: 30,
                                                fontWeight: FontWeight.bold,
                                                color: primaryGreen,
                                              ),
                                            ),
                                          ),
                                        )
                                      : Text(
                                          _getInitials(_fullName),
                                          style: const TextStyle(
                                            fontSize: 30,
                                            fontWeight: FontWeight.bold,
                                            color: primaryGreen,
                                          ),
                                        ),
                            ),
                          ),
                          // Badge de edición / cámara
                          Positioned(
                            bottom: 2,
                            right: 2,
                            child: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: primaryGreen,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2.5),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.15),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: _isUploadingAvatar
                                  ? const SizedBox(
                                      width: 15,
                                      height: 15,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.camera_alt,
                                      color: Colors.white,
                                      size: 15,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Nombre en negrita con capitalización correcta
                    Text(
                      _fullName.isNotEmpty ? _fullName : 'Cliente Modistapp',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: textDark,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),

                    // Correo electrónico
                    Text(
                      _email,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: textGrey,
                        fontWeight: FontWeight.normal,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Chip "Cliente Verificado"
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: primaryGreen.withValues(alpha: 0.09),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: primaryGreen.withValues(alpha: 0.2),
                          width: 1,
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified_rounded,
                            size: 14,
                            color: primaryGreen,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Cliente Verificado',
                            style: TextStyle(
                              color: primaryGreen,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 2. MÉTRICA / RESUMEN RÁPIDO (Stats Card)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor.withValues(alpha: 0.6)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildStatItem(
                        label: 'Pedidos Activos',
                        value: '$_activeOrdersCount',
                        icon: Icons.shopping_bag_outlined,
                      ),
                    ),
                    Container(height: 34, width: 1, color: borderColor),
                    Expanded(
                      child: _buildStatItem(
                        label: 'Medidas',
                        value: '$_measuresCount',
                        icon: Icons.straighten_rounded,
                      ),
                    ),
                    Container(height: 34, width: 1, color: borderColor),
                    Expanded(
                      child: _buildStatItem(
                        label: 'Sastrerías',
                        value: '$_workshopsCount',
                        icon: Icons.storefront_outlined,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // 3. SECCIÓN: AJUSTES DE CUENTA
              _buildSectionHeader('AJUSTES DE CUENTA'),
              _buildMenuCard([
                _buildMenuItem(
                  icon: Icons.straighten_rounded,
                  title: 'Mis Medidas',
                  subtitle: 'Fichas anatómicas y personalizadas',
                  onTap: () => _showMeasuresModal(context),
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.location_on_outlined,
                  title: 'Mis Direcciones',
                  subtitle: 'Ubicaciones para entregas y recogidas',
                  onTap: () => _showAddressesModal(context),
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.person_outline_rounded,
                  title: 'Editar Cuenta',
                  subtitle: 'Actualiza tu nombre y teléfono',
                  onTap: () => _showEditProfileModal(context),
                ),
              ]),

              const SizedBox(height: 24),

              // 4. SECCIÓN: PREFERENCIAS Y SOPORTE
              _buildSectionHeader('PREFERENCIAS Y SOPORTE'),
              _buildMenuCard([
                _buildSwitchMenuItem(
                  icon: Icons.notifications_none_rounded,
                  title: 'Notificaciones',
                  subtitle: 'Alertas de estado de pedidos',
                  value: _notificationsEnabled,
                  onChanged: (val) {
                    setState(() => _notificationsEnabled = val);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          val ? 'Notificaciones activadas' : 'Notificaciones desactivadas',
                        ),
                        duration: const Duration(seconds: 1),
                      ),
                    );
                  },
                ),
                _buildDivider(),
                _buildMenuItem(
                  icon: Icons.headset_mic_outlined,
                  title: 'Centro de Ayuda / Soporte',
                  subtitle: 'Contacto con el equipo de Modistapp',
                  onTap: () => _showHelpCenterModal(context),
                ),
              ]),

              const SizedBox(height: 24),

              // 5. SECCIÓN: SESIÓN
              _buildSectionHeader('SESIÓN'),
              _buildMenuCard([
                _buildMenuItem(
                  icon: Icons.logout_rounded,
                  title: 'Cerrar sesión',
                  subtitle: 'Finalizar sesión actual en este dispositivo',
                  textColor: Colors.red.shade400,
                  iconColor: Colors.red.shade400,
                  hideArrow: true,
                  trailing: _isLoggingOut
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.red.shade400,
                          ),
                        )
                      : null,
                  onTap: _isLoggingOut ? () {} : _handleSignOut,
                ),
              ]),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  /// Construye cada columna de la tarjeta de métricas
  Widget _buildStatItem({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: primaryGreen),
            const SizedBox(width: 6),
            Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: textDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12,
            color: textGrey,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  /// Subtítulo discreto para agrupar opciones
  Widget _buildSectionHeader(String title) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: textLightGrey,
            letterSpacing: 1.0,
          ),
        ),
      ),
    );
  }

  /// Contenedor redondeado tipo tarjeta blanca para los ítems de menú
  Widget _buildMenuCard(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }

  /// Ítem estándar de la lista de opciones
  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    String? subtitle,
    Color? textColor,
    Color? iconColor,
    bool hideArrow = false,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    final effectiveIconColor = iconColor ?? primaryGreen;
    return ListTile(
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: effectiveIconColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: effectiveIconColor, size: 21),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: textColor ?? textDark,
          fontSize: 15,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: textGrey),
            )
          : null,
      trailing: trailing ??
          (hideArrow
              ? null
              : const Icon(Icons.chevron_right_rounded, color: textLightGrey, size: 22)),
    );
  }

  /// Ítem con switch integrado para preferencias como Notificaciones
  Widget _buildSwitchMenuItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: primaryGreen.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: primaryGreen, size: 21),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          color: textDark,
          fontSize: 15,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 12, color: textGrey),
      ),
      trailing: Switch.adaptive(
        value: value,
        activeTrackColor: primaryGreen,
        onChanged: onChanged,
      ),
    );
  }

  /// Chip individual para mostrar valor de medida
  Widget _buildMeasureChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        '$label: $value',
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textDark),
      ),
    );
  }

  /// Separador horizontal sutil entre opciones de un mismo menú
  Widget _buildDivider() {
    return const Divider(
      height: 1,
      thickness: 1,
      indent: 58,
      endIndent: 16,
      color: borderColor,
    );
  }
}
