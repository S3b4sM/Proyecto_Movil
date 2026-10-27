import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/prenda.dart';
import '../models/taller.dart';
import '../models/usuario.dart';

/// Acceso a datos del taller: tabla talleres, catálogo, membresía y
/// las imágenes del bucket 'talleres_media'.
class TallerService {
  TallerService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  static const String _bucket = 'talleres_media';

  Future<Taller> obtenerTaller(String tallerId) async {
    final data =
        await _supabase.from('talleres').select().eq('id', tallerId).single();
    return Taller.fromJson(data);
  }

  /// Prendas/servicios activos del catálogo, en orden alfabético.
  Future<List<Prenda>> obtenerCatalogo(String tallerId) async {
    final data = await _supabase
        .from('catalogo_prendas')
        .select()
        .eq('taller_id', tallerId)
        .eq('activo', true)
        .order('nombre', ascending: true);
    return data.map(Prenda.fromJson).toList();
  }

  /// Rol del usuario actual en el taller, o null si no es miembro.
  Future<AppRole?> obtenerMiRol(String tallerId) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return null;

    final data = await _supabase
        .from('taller_members')
        .select('role')
        .eq('taller_id', tallerId)
        .eq('user_id', userId)
        .maybeSingle();
    if (data == null) return null;
    return AppRole.fromString(data['role'] as String);
  }

  /// Actualiza los datos editables del taller (solo admin, lo valida RLS).
  Future<Taller> actualizarDatos(
    String tallerId, {
    required String name,
    String? specialty,
    String? description,
    String? address,
    String? phone,
    int yearsExperience = 0,
  }) async {
    final data = await _supabase
        .from('talleres')
        .update({
          'name': name.trim(),
          'specialty': _textoONulo(specialty),
          'description': _textoONulo(description),
          'address': _textoONulo(address),
          'phone': _textoONulo(phone),
          'years_experience': yearsExperience,
        })
        .eq('id', tallerId)
        .select()
        .single();
    return Taller.fromJson(data);
  }

  /// Sube una foto a la galería del taller y devuelve su URL pública.
  Future<String> agregarFotoGaleria(
    String tallerId,
    Uint8List bytes,
    String extension,
  ) async {
    final url = await _subirImagen(tallerId, 'galeria', bytes, extension);
    await _supabase.rpc('add_galeria_foto', params: {
      'p_taller_id': tallerId,
      'p_url': url,
    });
    return url;
  }

  /// Sube la imagen de portada y la guarda en talleres.banner_url.
  Future<Taller> cambiarBanner(
    String tallerId,
    Uint8List bytes,
    String extension,
  ) async {
    final url = await _subirImagen(tallerId, 'banner', bytes, extension);
    final data = await _supabase
        .from('talleres')
        .update({'banner_url': url})
        .eq('id', tallerId)
        .select()
        .single();
    return Taller.fromJson(data);
  }

  // Las rutas empiezan por el id del taller: la política de Storage solo
  // deja subir al admin dentro de la carpeta de su propio taller.
  Future<String> _subirImagen(
    String tallerId,
    String carpeta,
    Uint8List bytes,
    String extension,
  ) async {
    final ext = extension.toLowerCase().replaceAll('.', '');
    final ruta = '$tallerId/$carpeta/${DateTime.now().millisecondsSinceEpoch}.$ext';

    await _supabase.storage.from(_bucket).uploadBinary(
          ruta,
          bytes,
          fileOptions: FileOptions(
            cacheControl: '3600',
            upsert: false,
            contentType: _contentType(ext),
          ),
        );
    return _supabase.storage.from(_bucket).getPublicUrl(ruta);
  }

  static String _contentType(String ext) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      case 'heic':
        return 'image/heic';
      default:
        return 'image/jpeg';
    }
  }

  static String? _textoONulo(String? valor) {
    final limpio = valor?.trim() ?? '';
    return limpio.isEmpty ? null : limpio;
  }
}
