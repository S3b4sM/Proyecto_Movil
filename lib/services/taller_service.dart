import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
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
    final data = await _supabase
        .from('talleres')
        .select()
        .eq('id', tallerId)
        .single();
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

  /// Actualiza los datos editables del taller (cualquier miembro, lo
  /// valida RLS).
  Future<Taller> actualizarDatos(
    String tallerId, {
    required String name,
    String? specialty,
    String? description,
    String? address,
    String? phone,
    int yearsExperience = 0,
    double? latitude,
    double? longitude,
  }) async {
    if ((latitude == null) != (longitude == null) ||
        (latitude != null &&
            (!latitude.isFinite || latitude < -90 || latitude > 90)) ||
        (longitude != null &&
            (!longitude.isFinite || longitude < -180 || longitude > 180))) {
      throw ArgumentError('Selecciona una ubicación válida para el taller.');
    }
    final data = await _supabase
        .from('talleres')
        .update({
          'name': name.trim(),
          if (latitude != null && longitude != null) ...{
            'latitude': latitude,
            'longitude': longitude,
          },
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
    await _supabase.rpc(
      'add_galeria_foto',
      params: {'p_taller_id': tallerId, 'p_url': url},
    );
    return url;
  }

  /// Sube la imagen de portada y la guarda en talleres.banner_url.
  Future<Taller> cambiarBanner(
    String tallerId,
    Uint8List bytes,
    String extension, {
    String? anterior,
  }) async {
    final url = await _subirImagen(tallerId, 'banner', bytes, extension);
    final data = await _supabase
        .from('talleres')
        .update({'banner_url': url})
        .eq('id', tallerId)
        .select()
        .single();
    await borrarArchivo(anterior);
    return Taller.fromJson(data);
  }

  /// Quita la portada y borra su archivo.
  Future<Taller> quitarBanner(Taller taller) async {
    final data = await _supabase
        .from('talleres')
        .update({'banner_url': null})
        .eq('id', taller.id)
        .select()
        .single();
    await borrarArchivo(taller.bannerUrl);
    return Taller.fromJson(data);
  }

  /// Sube el logo y lo guarda en talleres.logo_url (borra el anterior).
  Future<Taller> cambiarLogo(
    Taller taller,
    Uint8List bytes,
    String extension,
  ) async {
    final url = await _subirImagen(taller.id, 'logo', bytes, extension);
    final data = await _supabase
        .from('talleres')
        .update({'logo_url': url})
        .eq('id', taller.id)
        .select()
        .single();
    await borrarArchivo(taller.logoUrl);
    return Taller.fromJson(data);
  }

  /// Quita el logo y borra su archivo.
  Future<Taller> quitarLogo(Taller taller) async {
    final data = await _supabase
        .from('talleres')
        .update({'logo_url': null})
        .eq('id', taller.id)
        .select()
        .single();
    await borrarArchivo(taller.logoUrl);
    return Taller.fromJson(data);
  }

  /// Días mínimos de anticipación para pedir una prenda (0 = desde hoy).
  Future<Taller> guardarDiasAnticipacion(String tallerId, int dias) async {
    final data = await _supabase
        .from('talleres')
        .update({'dias_anticipacion': dias})
        .eq('id', tallerId)
        .select()
        .single();
    return Taller.fromJson(data);
  }

  /// Solo los días de anticipación de un taller (para los calendarios de
  /// pedidos). Sin la migración devuelve 0.
  Future<int> diasAnticipacion(String tallerId) async {
    try {
      final data = await _supabase
          .from('talleres')
          .select('dias_anticipacion')
          .eq('id', tallerId)
          .single();
      return (data['dias_anticipacion'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Guarda el horario de atención.
  Future<Taller> guardarHorario(String tallerId, HorarioTaller horario) async {
    final data = await _supabase
        .from('talleres')
        .update({'horario': horario.toJson()})
        .eq('id', tallerId)
        .select()
        .single();
    return Taller.fromJson(data);
  }

  /// Quita una foto de la galería y borra su archivo.
  Future<void> quitarFotoGaleria(String tallerId, String url) async {
    await _supabase.rpc(
      'quitar_galeria_foto',
      params: {'p_taller_id': tallerId, 'p_url': url},
    );
    await borrarArchivo(url);
  }

  /// Borra del bucket el archivo de una URL pública. Si no se puede (por
  /// ejemplo no es del bucket) solo lo registra: el dato ya se quitó.
  Future<void> borrarArchivo(String? url) async {
    final ruta = rutaEnBucket(url);
    if (ruta == null) return;
    try {
      await _supabase.storage.from(_bucket).remove([ruta]);
    } catch (e) {
      debugPrint('No se pudo borrar $ruta: $e');
    }
  }

  /// Ruta dentro del bucket a partir de la URL pública, o null.
  static String? rutaEnBucket(String? url) {
    if (url == null) return null;
    const marcador = '/$_bucket/';
    final i = url.indexOf(marcador);
    if (i < 0) return null;
    return Uri.decodeComponent(
      url.substring(i + marcador.length).split('?').first,
    );
  }

  // Las rutas empiezan por el id del taller: la política de Storage solo
  // deja subir al personal dentro de la carpeta de su propio taller.
  Future<String> _subirImagen(
    String tallerId,
    String carpeta,
    Uint8List bytes,
    String extension,
  ) async {
    final ext = extension.toLowerCase().replaceAll('.', '');
    final ruta =
        '$tallerId/$carpeta/${DateTime.now().millisecondsSinceEpoch}.$ext';

    await _supabase.storage
        .from(_bucket)
        .uploadBinary(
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
