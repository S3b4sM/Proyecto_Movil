import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/notificacion.dart';

/// Notificaciones del usuario actual, en tiempo real (tabla
/// notificaciones; RLS deja ver solo las propias).
class NotificacionesService {
  NotificacionesService({SupabaseClient? client}) : _cliente = client;

  // Se toma al usarlo (las pruebas reemplazan los métodos sin conectarse)
  final SupabaseClient? _cliente;
  SupabaseClient get _supabase => _cliente ?? Supabase.instance.client;

  /// Las 50 más recientes; emite de nuevo con cada cambio.
  Stream<List<Notificacion>> escuchar() {
    final usuario = _supabase.auth.currentUser?.id;
    if (usuario == null) return Stream.value(const []);
    return _supabase
        .from('notificaciones')
        .stream(primaryKey: ['id'])
        .eq('usuario_id', usuario)
        .order('created_at', ascending: false)
        .limit(50)
        .map((filas) => filas.map(Notificacion.fromJson).toList());
  }

  Future<void> marcarLeida(String id) async {
    await _supabase.from('notificaciones').update({'leida': true}).eq('id', id);
  }

  Future<void> marcarTodasLeidas() async {
    final usuario = _supabase.auth.currentUser?.id;
    if (usuario == null) return;
    await _supabase
        .from('notificaciones')
        .update({'leida': true})
        .eq('usuario_id', usuario)
        .eq('leida', false);
  }

  Future<void> borrarLeidas() async {
    final usuario = _supabase.auth.currentUser?.id;
    if (usuario == null) return;
    await _supabase.from('notificaciones').delete().eq('usuario_id', usuario).eq('leida', true);
  }
}
