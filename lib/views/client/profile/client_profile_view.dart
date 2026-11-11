import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/auth_gate.dart';
import '../../../core/app_colors.dart';
import '../../../core/app_error.dart';
import '../widgets/order_detail_sheet.dart';
import 'widgets/account_sheets.dart';
import 'widgets/addresses_sheet.dart';
import '../../../controllers/medidas_controller.dart';
import '../../../services/medidas_service.dart';
import '../../medidas/fichas_medidas_view.dart';
import 'widgets/profile_ui.dart';

/// Vista de Perfil del Cliente para Modistapp.
///
/// Muestra la información del usuario autenticado, el avance de su perfil y
/// da acceso a la gestión de foto, datos personales, medidas, direcciones,
/// contraseña, notificaciones, ayuda y cierre de sesión.
class ClientProfileView extends StatefulWidget {
  const ClientProfileView({super.key});

  @override
  State<ClientProfileView> createState() => _ClientProfileViewState();
}

class _ClientProfileViewState extends State<ClientProfileView> {
  final SupabaseClient _supabase = Supabase.instance.client;

  static const String _nombrePorDefecto = 'Cliente Modistapp';
  static const List<String> _mesesLargos = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];

  bool _isLoading = true;
  bool _isLoggingOut = false;
  bool _isUploadingAvatar = false;
  bool _notificationsEnabled = true;

  String _fullName = '';
  String _email = '';
  String _phone = '';
  String _city = '';
  String? _avatarUrl;

  /// Bytes de la foto cuando está guardada como imagen en `profiles.avatar_url`
  Uint8List? _avatarBytes;
  DateTime? _miembroDesde;

  int _activeOrdersCount = 0;
  int _measuresCount = 0;
  List<Map<String, dynamic>> _addresses = [];

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  String _getInitials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  /// Carga perfil (metadatos + tabla `profiles`), direcciones y contadores
  Future<void> _loadProfileData({bool mostrarCarga = true}) async {
    if (!mounted) return;
    if (mostrarCarga) setState(() => _isLoading = true);

    final user = _supabase.auth.currentUser;
    if (user != null) {
      final meta = user.userMetadata ?? {};
      _email = user.email ?? '';
      _fullName = AccountSheets.capitalizar(
        (meta['full_name'] ?? '').toString(),
      );
      _phone = (meta['phone'] ?? '').toString().trim();
      _city = (meta['city'] ?? '').toString().trim();
      _notificationsEnabled = meta['notificaciones'] != false;
      _miembroDesde = DateTime.tryParse(user.createdAt)?.toLocal();
      _addresses = AddressesSheet.leer();

      try {
        final profile = await _supabase
            .from('profiles')
            .select('full_name, phone, city, avatar_url')
            .eq('id', user.id)
            .maybeSingle();
        if (profile != null) {
          final n = (profile['full_name'] ?? '').toString();
          final p = (profile['phone'] ?? '').toString().trim();
          final c = (profile['city'] ?? '').toString().trim();
          final a = (profile['avatar_url'] ?? '').toString().trim();
          // `profiles` manda: si un dato se borró ahí, también se ve vacío aquí
          _fullName = AccountSheets.capitalizar(n);
          _phone = p;
          _city = c;
          _ponerAvatar(a.isEmpty ? null : a);
        }
      } catch (e) {
        debugPrint('Error al consultar profiles: $e');
      }

      try {
        final pedidos = await _supabase
            .from('pedidos')
            .select('id')
            .eq('cliente_id', user.id)
            .neq('estado', 'Entregado');
        _activeOrdersCount = (pedidos as List).length;
      } catch (e) {
        debugPrint('Error al consultar pedidos activos: $e');
      }

      await _contarMedidas();
    }

    if (_fullName.isEmpty) _fullName = _nombrePorDefecto;
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _contarMedidas() async {
    try {
      _measuresCount = (await MedidasService().misFichas()).length;
    } catch (e) {
      debugPrint('Error al consultar fichas de medidas: $e');
    }
  }

  // ==========================================
  // FOTO DE PERFIL
  // ==========================================
  // La foto se reduce y se guarda como imagen codificada (data URL) en
  // `profiles.avatar_url`, así no depende de un bucket de Storage.
  // También se aceptan URLs http por si más adelante se usa un bucket.

  /// Tamaño máximo de la foto ya reducida (la columna guarda texto)
  static const int _maxBytesAvatar = 600 * 1024;
  static const Map<String, String> _tiposAvatar = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
  };

  /// Actualiza la foto en memoria y decodifica sus bytes una sola vez
  void _ponerAvatar(String? valor) {
    _avatarUrl = valor;
    _avatarBytes = null;
    if (valor != null && valor.startsWith('data:')) {
      try {
        _avatarBytes = UriData.parse(valor).contentAsBytes();
      } catch (e) {
        debugPrint('Foto de perfil con formato no válido: $e');
        _avatarUrl = null;
      }
    }
  }

  /// Guarda la foto (o null para quitarla) en `profiles.avatar_url`
  Future<void> _guardarAvatar(String? valor) async {
    final user = _supabase.auth.currentUser!;
    await _supabase
        .from('profiles')
        .update({'avatar_url': valor})
        .eq('id', user.id);

    // Versiones anteriores guardaban la foto también en los metadatos de la
    // cuenta; se limpia para no inflar la sesión.
    if (user.userMetadata?['avatar_url'] != null) {
      await _supabase.auth.updateUser(
        UserAttributes(data: {'avatar_url': null}),
      );
    }
  }

  void _mostrarOpcionesFoto() {
    final tieneFoto = _avatarUrl != null;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SheetHandle(),
                _avatar(size: 120, conBorde: true),
                const SizedBox(height: 14),
                const Text(
                  'Foto de perfil',
                  style: TextStyle(
                    fontFamily: 'Cormorant',
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Imagen JPG, PNG o WEBP desde tus archivos',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textGrey),
                ),
                const SizedBox(height: 18),
                ProfileUI.botonPrincipal(
                  texto: tieneFoto ? 'Cambiar foto' : 'Elegir foto',
                  icono: Icons.folder_open_outlined,
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _elegirYSubirFoto();
                  },
                ),
                if (tieneFoto) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: TextButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _eliminarFoto();
                      },
                      icon: const Icon(Icons.delete_outline, size: 20),
                      label: const Text(
                        'Eliminar foto',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.danger,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  /// Elige una imagen desde los archivos del dispositivo y la guarda en el perfil
  Future<void> _elegirYSubirFoto() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    try {
      // Se reduce a 400 px: suficiente para el avatar y liviana para guardarla
      final XFile? image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 400,
        maxHeight: 400,
        imageQuality: 75,
      );
      if (image == null) return;

      final ext = image.name.split('.').last.toLowerCase();
      final tipo = _tiposAvatar[ext];
      if (tipo == null) {
        if (mounted) {
          ProfileUI.aviso(
            context,
            'Formato no permitido. Usa una imagen JPG, PNG o WEBP.',
            error: true,
          );
        }
        return;
      }

      final Uint8List bytes = await image.readAsBytes();
      if (bytes.length > _maxBytesAvatar) {
        if (mounted) {
          ProfileUI.aviso(
            context,
            'La imagen es muy pesada. Prueba con otra o con una captura más pequeña.',
            error: true,
          );
        }
        return;
      }

      setState(() => _isUploadingAvatar = true);

      final dataUrl = UriData.fromBytes(bytes, mimeType: tipo).toString();
      await _guardarAvatar(dataUrl);

      if (!mounted) return;
      setState(() {
        _ponerAvatar(dataUrl);
        _isUploadingAvatar = false;
      });
      ProfileUI.aviso(context, 'Foto de perfil actualizada');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingAvatar = false);
      ProfileUI.aviso(
        context,
        'No se pudo guardar la foto: ${mensajeDeError(e)}',
        error: true,
      );
    }
  }

  Future<void> _eliminarFoto() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    final ok = await ProfileUI.confirmar(
      context,
      titulo: 'Eliminar foto',
      mensaje: 'Tu perfil volverá a mostrar tus iniciales.',
      confirmar: 'Eliminar',
    );
    if (!ok || !mounted) return;

    setState(() => _isUploadingAvatar = true);
    try {
      await _guardarAvatar(null);

      if (!mounted) return;
      setState(() {
        _ponerAvatar(null);
        _isUploadingAvatar = false;
      });
      ProfileUI.aviso(context, 'Foto de perfil eliminada');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingAvatar = false);
      ProfileUI.aviso(
        context,
        'No se pudo eliminar la foto: ${mensajeDeError(e)}',
        error: true,
      );
    }
  }

  // ==========================================
  // ACCIONES DEL MENÚ
  // ==========================================

  Future<void> _editarDatos() async {
    final guardado = await AccountSheets.editarDatos(
      context,
      nombre: _fullName == _nombrePorDefecto ? '' : _fullName,
      telefono: _phone,
      ciudad: _city,
      email: _email,
    );
    if (guardado) _loadProfileData(mostrarCarga: false);
  }

  Future<void> _abrirMedidas() async {
    final controller = MedidasController.miCuenta();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FichasMedidasView(controller: controller),
      ),
    );
    controller.dispose();
    await _contarMedidas();
    if (mounted) setState(() {});
  }

  void _abrirDirecciones() {
    AddressesSheet.mostrar(
      context,
      onChanged: () {
        if (!mounted) return;
        setState(() {
          _addresses = AddressesSheet.leer();
          final ciudad =
              _supabase.auth.currentUser?.userMetadata?['city']?.toString() ??
              '';
          if (ciudad.isNotEmpty) _city = ciudad;
        });
      },
    );
  }

  Future<void> _cambiarNotificaciones(bool valor) async {
    setState(() => _notificationsEnabled = valor);
    try {
      await _supabase.auth.updateUser(
        UserAttributes(data: {'notificaciones': valor}),
      );
      if (mounted) {
        ProfileUI.aviso(
          context,
          valor ? 'Notificaciones activadas' : 'Notificaciones desactivadas',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _notificationsEnabled = !valor);
      ProfileUI.aviso(
        context,
        'No se pudo guardar la preferencia: $e',
        error: true,
      );
    }
  }

  Future<void> _handleSignOut() async {
    final ok = await ProfileUI.confirmar(
      context,
      titulo: 'Cerrar sesión',
      mensaje: '¿Seguro que quieres salir de tu cuenta de Modistapp?',
      confirmar: 'Cerrar sesión',
    );
    if (!ok || !mounted) return;

    setState(() => _isLoggingOut = true);
    try {
      await _supabase.auth.signOut();
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const AuthGate()),
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        ProfileUI.aviso(context, 'Error al cerrar sesión: $e', error: true);
      }
    } finally {
      if (mounted) setState(() => _isLoggingOut = false);
    }
  }

  // ==========================================
  // AVANCE DEL PERFIL
  // ==========================================

  /// Pasos para completar el perfil: (completo, texto pendiente, acción)
  List<(bool, String, VoidCallback)> get _pasosPerfil => [
    (_avatarUrl != null, 'Agrega una foto de perfil', _mostrarOpcionesFoto),
    (_phone.isNotEmpty, 'Agrega tu teléfono', _editarDatos),
    (_city.isNotEmpty, 'Indica tu ciudad', _editarDatos),
    (_measuresCount > 0, 'Registra tus medidas', _abrirMedidas),
    (_addresses.isNotEmpty, 'Agrega una dirección', _abrirDirecciones),
  ];

  // ==========================================
  // BUILD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.bgColor,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primaryGreen),
        ),
      );
    }

    final principal =
        _addresses.where((d) => d['es_principal'] == true).firstOrNull ??
        _addresses.firstOrNull;

    return Scaffold(
      backgroundColor: AppColors.bgColor,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primaryGreen,
          onRefresh: () => _loadProfileData(mostrarCarga: false),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Mi perfil',
                  style: TextStyle(
                    fontFamily: 'Cormorant',
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 16),
                _buildTarjetaPerfil(),
                _buildAvance(),
                const SizedBox(height: 24),

                _tituloSeccion('Mi cuenta'),
                _menu([
                  _itemMenu(
                    icono: Icons.person_outline,
                    titulo: 'Datos personales',
                    detalle: [_phone, _city]
                        .where((x) => x.isNotEmpty)
                        .join(' · ')
                        .ifEmpty('Nombre, teléfono y ciudad'),
                    onTap: _editarDatos,
                  ),
                  _itemMenu(
                    icono: Icons.straighten,
                    titulo: 'Mis medidas',
                    detalle: _measuresCount == 0
                        ? 'Fichas de dama y caballero'
                        : '$_measuresCount ${_measuresCount == 1 ? 'ficha guardada' : 'fichas guardadas'}',
                    color: AppColors.goldDark,
                    onTap: _abrirMedidas,
                  ),
                  _itemMenu(
                    icono: Icons.location_on_outlined,
                    titulo: 'Mis direcciones',
                    detalle: principal == null
                        ? 'Para entregas y recogidas'
                        : '${principal['titulo'] ?? 'Principal'} · ${principal['direccion'] ?? ''}',
                    color: const Color(0xFF4A6378),
                    onTap: _abrirDirecciones,
                  ),
                  _itemMenu(
                    icono: Icons.lock_outline,
                    titulo: 'Seguridad',
                    detalle: 'Cambiar contraseña',
                    color: AppColors.textGrey,
                    onTap: () => AccountSheets.cambiarContrasena(context),
                  ),
                ]),
                const SizedBox(height: 24),

                _tituloSeccion('Preferencias'),
                _menu([
                  _itemMenu(
                    icono: Icons.notifications_none_outlined,
                    titulo: 'Notificaciones',
                    detalle: 'Avisos del estado de tus pedidos',
                    onTap: () => _cambiarNotificaciones(!_notificationsEnabled),
                    trailing: Switch(
                      value: _notificationsEnabled,
                      activeTrackColor: AppColors.primaryGreen,
                      onChanged: _cambiarNotificaciones,
                    ),
                  ),
                  _itemMenu(
                    icono: Icons.menu_book_outlined,
                    titulo: 'Guía de medidas',
                    detalle: 'Cómo medirte en casa',
                    color: AppColors.goldDark,
                    onTap: () => AccountSheets.guiaMedidas(context),
                  ),
                  _itemMenu(
                    icono: Icons.support_agent_outlined,
                    titulo: 'Centro de ayuda',
                    detalle: 'Preguntas frecuentes y contacto',
                    onTap: () => AccountSheets.ayuda(context),
                  ),
                ]),
                const SizedBox(height: 28),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: _isLoggingOut ? null : _handleSignOut,
                    icon: _isLoggingOut
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.danger,
                            ),
                          )
                        : const Icon(Icons.logout, size: 20),
                    label: const Text(
                      'Cerrar sesión',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: BorderSide(
                        color: AppColors.danger.withValues(alpha: 0.4),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Center(
                  child: Text(
                    'Modistapp · v1.0.0',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFF9AA096)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Tarjeta principal con foto, nombre, insignias y métricas
  Widget _buildTarjetaPerfil() {
    final user = _supabase.auth.currentUser;
    final verificado = user?.emailConfirmedAt != null;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryGreen, AppColors.accentGreen],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryGreen.withValues(alpha: 0.28),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -24,
            top: -24,
            child: Icon(
              Icons.content_cut,
              size: 130,
              color: Colors.white.withValues(alpha: 0.06),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: _isUploadingAvatar ? null : _mostrarOpcionesFoto,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          _avatar(size: 82, conBorde: true),
                          if (_isUploadingAvatar)
                            Positioned.fill(
                              child: Container(
                                decoration: const BoxDecoration(
                                  color: Colors.black38,
                                  shape: BoxShape.circle,
                                ),
                                child: const Center(
                                  child: SizedBox(
                                    width: 26,
                                    height: 26,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: AppColors.gold,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.primaryGreen,
                                  width: 2,
                                ),
                              ),
                              child: const Icon(
                                Icons.edit,
                                size: 13,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _fullName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Cormorant',
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              if (verificado)
                                _insignia(Icons.verified, 'Verificado'),
                              if (_miembroDesde != null)
                                _insignia(
                                  Icons.event_outlined,
                                  'Desde ${_mesesLargos[_miembroDesde!.month - 1]} ${_miembroDesde!.year}',
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        _metrica(
                          '$_activeOrdersCount',
                          'Pedidos activos',
                          null,
                        ),
                        _divisor(),
                        _metrica(
                          '$_measuresCount',
                          'Fichas de medidas',
                          _abrirMedidas,
                        ),
                        _divisor(),
                        _metrica(
                          '${_addresses.length}',
                          'Direcciones',
                          _abrirDirecciones,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatar({required double size, bool conBorde = false}) {
    final iniciales = Center(
      child: Text(
        _getInitials(_fullName),
        style: TextStyle(
          fontFamily: 'Cormorant',
          fontSize: size * 0.34,
          fontWeight: FontWeight.bold,
          color: AppColors.primaryGreen,
        ),
      ),
    );

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(conBorde ? 3 : 0),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.gold,
        border: conBorde ? null : Border.all(color: AppColors.borderColor),
      ),
      child: ClipOval(
        child: Container(
          color: AppColors.lightGreen,
          child: _avatarBytes != null
              ? Image.memory(
                  _avatarBytes!,
                  fit: BoxFit.cover,
                  width: size,
                  height: size,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => iniciales,
                )
              : _avatarUrl == null
              ? iniciales
              : Image.network(
                  _avatarUrl!,
                  fit: BoxFit.cover,
                  width: size,
                  height: size,
                  errorBuilder: (_, _, _) => iniciales,
                  loadingBuilder: (context, child, progreso) => progreso == null
                      ? child
                      : const Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primaryGreen,
                          ),
                        ),
                ),
        ),
      ),
    );
  }

  Widget _insignia(IconData icono, String texto) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 13, color: AppColors.gold),
          const SizedBox(width: 4),
          Text(
            texto,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metrica(String valor, String etiqueta, VoidCallback? onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          children: [
            Text(
              valor,
              style: const TextStyle(
                fontFamily: 'Cormorant',
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              etiqueta,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }

  Widget _divisor() =>
      Container(width: 1, color: Colors.white.withValues(alpha: 0.15));

  /// Tarjeta de avance del perfil con el siguiente paso sugerido
  Widget _buildAvance() {
    final pasos = _pasosPerfil;
    final hechos = pasos.where((p) => p.$1).length;
    if (hechos == pasos.length) return const SizedBox.shrink();
    final siguiente = pasos.firstWhere((p) => !p.$1);
    final porcentaje = hechos / pasos.length;

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Material(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: siguiente.$3,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 46,
                  height: 46,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: porcentaje,
                        strokeWidth: 4.5,
                        backgroundColor: AppColors.gold.withValues(alpha: 0.2),
                        valueColor: const AlwaysStoppedAnimation(
                          AppColors.goldDark,
                        ),
                      ),
                      Center(
                        child: Text(
                          '${(porcentaje * 100).round()}%',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.goldDark,
                          ),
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
                      const Text(
                        'Completa tu perfil',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Siguiente: ${siguiente.$2.toLowerCase()}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textGrey,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 15,
                  color: AppColors.goldDark,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tituloSeccion(String titulo) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Text(
        titulo,
        style: const TextStyle(
          fontFamily: 'Cormorant',
          fontSize: 17,
          fontWeight: FontWeight.bold,
          color: AppColors.textDark,
        ),
      ),
    );
  }

  Widget _menu(List<Widget> items) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderColor),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            items[i],
            if (i < items.length - 1)
              const Divider(
                height: 1,
                indent: 68,
                endIndent: 16,
                color: AppColors.borderColor,
              ),
          ],
        ],
      ),
    );
  }

  Widget _itemMenu({
    required IconData icono,
    required String titulo,
    required String detalle,
    required VoidCallback onTap,
    Color color = AppColors.primaryGreen,
    Widget? trailing,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            ProfileUI.iconoSuave(icono, color: color),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detalle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textGrey,
                    ),
                  ),
                ],
              ),
            ),
            trailing ??
                const Icon(Icons.chevron_right, color: Color(0xFF9AA096)),
          ],
        ),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String alternativa) => isEmpty ? alternativa : this;
}
