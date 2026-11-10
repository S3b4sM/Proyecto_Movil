import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/resena.dart';

/// Reseñas mutuas cliente <-> taller (tabla resenas). Se escriben con el
/// RPC calificar_pedido: el servidor decide de qué lado escribe quien llama.
class ResenasService {
  ResenasService({SupabaseClient? client}) : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  /// Crea o actualiza la calificación de quien llama para un pedido
  /// entregado.
  Future<Resena> calificarPedido({
    required String pedidoId,
    required int calificacion,
    String? comentario,
    List<String> etiquetas = const [],
  }) async {
    final fila = await _supabase.rpc<Map<String, dynamic>>('calificar_pedido', params: {
      'p_pedido_id': pedidoId,
      'p_calificacion': calificacion,
      'p_comentario': comentario,
      'p_etiquetas': etiquetas,
    });
    return Resena.fromJson(fila);
  }

  /// Las reseñas de un pedido que quien llama puede ver (hasta una por lado).
  Future<List<Resena>> deUnPedido(String pedidoId) async {
    final filas = await _supabase.from('resenas').select().eq('pedido_id', pedidoId);
    return filas.map(Resena.fromJson).toList();
  }

  /// Reseñas de varios pedidos a la vez (pedido -> reseñas).
  Future<Map<String, List<Resena>>> dePedidos(List<String> pedidoIds) async {
    if (pedidoIds.isEmpty) return {};
    final filas = await _supabase.from('resenas').select().inFilter('pedido_id', pedidoIds);
    final mapa = <String, List<Resena>>{};
    for (final r in filas.map(Resena.fromJson)) {
      mapa.putIfAbsent(r.pedidoId, () => []).add(r);
    }
    return mapa;
  }

  /// Lo que dicen los clientes de un taller, las más recientes primero.
  Future<List<Resena>> deTaller(String tallerId, {int limite = 20}) async {
    final filas = await _supabase
        .from('resenas')
        .select()
        .eq('taller_id', tallerId)
        .eq('autor', 'cliente')
        .order('updated_at', ascending: false)
        .limit(limite);
    return filas.map(Resena.fromJson).toList();
  }

  /// Promedio y total de varios talleres (taller -> resumen).
  Future<Map<String, ResumenCalificacion>> resumenTalleres(List<String> tallerIds) async {
    if (tallerIds.isEmpty) return {};
    final filas = await _supabase.from('resumen_talleres').select().inFilter('taller_id', tallerIds);
    return {for (final f in filas) f['taller_id'] as String: ResumenCalificacion.fromJson(f)};
  }

  /// Reputación de los clientes en todos los talleres (cliente -> resumen).
  Future<Map<String, ResumenCalificacion>> resumenClientes(List<String> clienteIds) async {
    if (clienteIds.isEmpty) return {};
    final filas = await _supabase.rpc<List<dynamic>>('resumen_clientes', params: {'p_cliente_ids': clienteIds});
    return {
      for (final f in filas.cast<Map<String, dynamic>>()) f['cliente_id'] as String: ResumenCalificacion.fromJson(f),
    };
  }
}
