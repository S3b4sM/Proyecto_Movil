import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/pedido.dart';

/// Acceso a la tabla pedidos.
class PedidoService {
  PedidoService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  /// Pedidos del taller, los más recientes primero, con el nombre del
  /// cliente y de la prenda.
  Future<List<Pedido>> obtenerPedidos(String tallerId) async {
    final data = await _supabase
        .from('pedidos')
        .select('*, clientes (nombre_completo), catalogo_prendas (nombre)')
        .eq('taller_id', tallerId)
        .order('created_at', ascending: false);
    return data.map(Pedido.fromJson).toList();
  }
}
