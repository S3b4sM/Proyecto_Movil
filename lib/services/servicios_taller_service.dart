import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/servicio_taller.dart';

/// Servicios que ofrece el taller (tabla servicios_taller).
/// RLS: todos los ven; cualquier miembro del taller los gestiona.
class ServiciosTallerService {
  ServiciosTallerService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  Future<List<ServicioTaller>> obtener(String tallerId) async {
    final data = await _supabase
        .from('servicios_taller')
        .select()
        .eq('taller_id', tallerId)
        .order('orden', ascending: true)
        .order('created_at', ascending: true);
    return data.map(ServicioTaller.fromJson).toList();
  }

  Future<ServicioTaller> guardar({
    required String tallerId,
    String? id,
    required String nombre,
    String? descripcion,
    double? precioDesde,
    String? duracion,
  }) async {
    final fila = {
      'nombre': nombre.trim(),
      'descripcion': _textoONulo(descripcion),
      'precio_desde': precioDesde,
      'duracion': _textoONulo(duracion),
    };
    final data = id == null
        ? await _supabase
            .from('servicios_taller')
            .insert({...fila, 'taller_id': tallerId})
            .select()
            .single()
        : await _supabase
            .from('servicios_taller')
            .update(fila)
            .eq('id', id)
            .select()
            .single();
    return ServicioTaller.fromJson(data);
  }

  Future<void> eliminar(String id) async {
    await _supabase.from('servicios_taller').delete().eq('id', id);
  }

  static String? _textoONulo(String? valor) {
    final limpio = valor?.trim() ?? '';
    return limpio.isEmpty ? null : limpio;
  }
}
