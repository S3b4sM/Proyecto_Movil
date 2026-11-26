import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/imagenes.dart';
import '../models/prenda.dart';

/// Catálogo de trabajos del taller (tabla catalogo_prendas) y sus fotos
/// (bucket "talleres_media", carpeta `<taller_id>/catalogo/`).
///
/// RLS: cualquier miembro del taller agrega, edita y elimina trabajos
/// (migración 20261031090000_mi_negocio.sql).
class CatalogoService {
  CatalogoService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  static const String _bucket = 'talleres_media';

  /// Trabajos activos del catálogo, los más recientes primero. No incluye
  /// las prendas o servicios agregados desde un pedido (no tienen foto).
  Future<List<Prenda>> obtenerCatalogo(String tallerId) async {
    final data = await _supabase
        .from('catalogo_prendas')
        .select()
        .eq('taller_id', tallerId)
        .eq('activo', true)
        .or('tipo.is.null,tipo.neq.${Prenda.tipoServicio}')
        .order('created_at', ascending: false);
    return data.map(Prenda.fromJson).toList();
  }

  /// Sube una foto del catálogo y devuelve su URL pública.
  Future<String> subirImagen(
    String tallerId,
    Uint8List bytes,
    String extension,
  ) async {
    final ext = extension.toLowerCase().replaceAll('.', '');
    final ruta =
        '$tallerId/catalogo/${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _supabase.storage.from(_bucket).uploadBinary(
          ruta,
          bytes,
          fileOptions: FileOptions(
            cacheControl: '3600',
            upsert: false,
            contentType: tipoImagen(ext),
          ),
        );
    return _supabase.storage.from(_bucket).getPublicUrl(ruta);
  }

  /// El servidor registra como autor al usuario actual.
  Future<Prenda> crear({
    required String tallerId,
    required String nombre,
    String? tipo,
    String? descripcion,
    double precioBase = 0,
    String? imagenUrl,
  }) async {
    final data = await _supabase
        .from('catalogo_prendas')
        .insert({
          'taller_id': tallerId,
          'nombre': nombre.trim(),
          'tipo': _textoONulo(tipo),
          'descripcion': _textoONulo(descripcion),
          'precio_base': precioBase,
          'imagen_url': imagenUrl,
        })
        .select()
        .single();
    return Prenda.fromJson(data);
  }

  Future<Prenda> actualizar(
    String prendaId, {
    required String nombre,
    String? tipo,
    String? descripcion,
    double precioBase = 0,
    String? imagenUrl,
  }) async {
    final data = await _supabase
        .from('catalogo_prendas')
        .update({
          'nombre': nombre.trim(),
          'tipo': _textoONulo(tipo),
          'descripcion': _textoONulo(descripcion),
          'precio_base': precioBase,
          'imagen_url': imagenUrl,
        })
        .eq('id', prendaId)
        .select()
        .maybeSingle();
    // Con RLS, editar algo ajeno no da error: no devuelve filas
    if (data == null) {
      throw const PostgrestException(
        message: 'No tienes permiso para editar este trabajo.',
        code: '42501',
      );
    }
    return Prenda.fromJson(data);
  }

  Future<void> eliminar(String prendaId) async {
    final borradas = await _supabase
        .from('catalogo_prendas')
        .delete()
        .eq('id', prendaId)
        .select('id');
    if (borradas.isEmpty) {
      throw const PostgrestException(
        message: 'No tienes permiso para eliminar este trabajo.',
        code: '42501',
      );
    }
  }

  static String? _textoONulo(String? valor) {
    final limpio = valor?.trim() ?? '';
    return limpio.isEmpty ? null : limpio;
  }
}
