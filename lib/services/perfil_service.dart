import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/imagenes.dart';
import '../models/usuario.dart';

/// Tipo de foto personal del usuario.
enum FotoPerfil {
  avatar('avatar_url'),
  portada('portada_url');

  const FotoPerfil(this.columna);

  /// Columna de profiles donde se guarda la URL.
  final String columna;
}

/// Perfil personal del usuario con sesión (tabla profiles), sus fotos
/// (bucket "perfiles", carpeta `<user_id>/`) y su contraseña (Supabase
/// Auth). Las políticas RLS solo permiten tocar lo propio.
class PerfilService {
  PerfilService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  static const String _bucket = 'perfiles';
  static const String _columnas =
      'id, email, full_name, phone, city, avatar_url, portada_url, created_at';

  String get _userId {
    final id = _supabase.auth.currentUser?.id;
    if (id == null) throw const AuthException('No hay una sesión activa.');
    return id;
  }

  Future<Usuario> obtenerMiPerfil() async {
    final data = await _supabase
        .from('profiles')
        .select(_columnas)
        .eq('id', _userId)
        .single();
    return Usuario.fromJson(data);
  }

  Future<Usuario> actualizarMiPerfil({
    required String fullName,
    String? phone,
    String? city,
  }) async {
    final data = await _supabase
        .from('profiles')
        .update({
          'full_name': fullName.trim(),
          'phone': _textoONulo(phone),
          'city': _textoONulo(city),
        })
        .eq('id', _userId)
        .select(_columnas)
        .single();

    // Mantiene el nombre de los metadatos de Auth (lo usan los saludos)
    await _supabase.auth.updateUser(
      UserAttributes(data: {'full_name': fullName.trim()}),
    );
    return Usuario.fromJson(data);
  }

  /// Sube la foto de perfil o de portada y la guarda en el perfil.
  Future<Usuario> cambiarFoto(
    FotoPerfil tipo,
    Uint8List bytes,
    String extension,
  ) async {
    final ext = extension.toLowerCase().replaceAll('.', '');
    final ruta =
        '$_userId/${tipo.name}_${DateTime.now().millisecondsSinceEpoch}.$ext';

    await _supabase.storage.from(_bucket).uploadBinary(
          ruta,
          bytes,
          fileOptions: FileOptions(
            cacheControl: '3600',
            upsert: false,
            contentType: tipoImagen(ext),
          ),
        );
    final url = _supabase.storage.from(_bucket).getPublicUrl(ruta);

    final data = await _supabase
        .from('profiles')
        .update({tipo.columna: url})
        .eq('id', _userId)
        .select(_columnas)
        .single();
    return Usuario.fromJson(data);
  }

  Future<void> cambiarContrasena(String nueva) async {
    await _supabase.auth.updateUser(UserAttributes(password: nueva));
  }

  static String? _textoONulo(String? valor) {
    final limpio = valor?.trim() ?? '';
    return limpio.isEmpty ? null : limpio;
  }
}

