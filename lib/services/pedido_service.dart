import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/pago.dart';
import '../models/pedido.dart';

/// Acceso a las tablas pedidos y pagos.
class PedidoService {
  PedidoService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  static const String _columnas =
      '*, clientes (nombre_completo), catalogo_prendas (nombre)';

  /// Pedidos del taller, los más recientes primero, con el nombre del
  /// cliente y de la prenda.
  Future<List<Pedido>> obtenerPedidos(String tallerId) async {
    final data = await _supabase
        .from('pedidos')
        .select(_columnas)
        .eq('taller_id', tallerId)
        .order('created_at', ascending: false);
    return data.map(Pedido.fromJson).toList();
  }

  /// Pedidos sin entregar cuya fecha de entrega cae entre [desde] y
  /// [hasta] (para la agenda).
  Future<List<Pedido>> conEntregaEntre(String tallerId, DateTime desde, DateTime hasta) async {
    String dia(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final data = await _supabase
        .from('pedidos')
        .select(_columnas)
        .eq('taller_id', tallerId)
        .neq('estado', EstadoPedido.entregado.valor)
        .gte('fecha_entrega', dia(desde))
        .lt('fecha_entrega', dia(hasta))
        .order('fecha_entrega');
    return data.map(Pedido.fromJson).toList();
  }

  Future<Pedido> obtenerPedido(String pedidoId) async {
    final data = await _supabase
        .from('pedidos')
        .select(_columnas)
        .eq('id', pedidoId)
        .single();
    return Pedido.fromJson(data);
  }

  Future<Pedido> crearPedido({
    required String tallerId,
    required String clienteId,
    String? prendaId,
    required double precioTotal,
    DateTime? fechaEntrega,
    String? observaciones,
  }) async {
    final data = await _supabase
        .from('pedidos')
        .insert({
          'taller_id': tallerId,
          'cliente_id': clienteId,
          'prenda_id': prendaId,
          'precio_total': precioTotal,
          'fecha_entrega': _fecha(fechaEntrega),
          'observaciones': _textoONulo(observaciones),
        })
        .select(_columnas)
        .single();
    return Pedido.fromJson(data);
  }

  Future<Pedido> cambiarEstado(String pedidoId, EstadoPedido estado) async {
    final data = await _supabase
        .from('pedidos')
        .update({'estado': estado.valor})
        .eq('id', pedidoId)
        .select(_columnas)
        .single();
    return Pedido.fromJson(data);
  }

  /// Edita precio, fecha de entrega y notas (null en fecha la quita).
  Future<Pedido> actualizarPedido(
    String pedidoId, {
    required double precioTotal,
    DateTime? fechaEntrega,
    String? observaciones,
  }) async {
    final data = await _supabase
        .from('pedidos')
        .update({
          'precio_total': precioTotal,
          'fecha_entrega': _fecha(fechaEntrega),
          'observaciones': _textoONulo(observaciones),
        })
        .eq('id', pedidoId)
        .select(_columnas)
        .single();
    return Pedido.fromJson(data);
  }

  /// Rechaza una solicitud pendiente: el servidor avisa al cliente por el
  /// chat y borra la solicitud (función rechazar_solicitud).
  Future<void> rechazarSolicitud(String pedidoId) async {
    await _supabase.rpc('rechazar_solicitud', params: {'p_pedido_id': pedidoId});
  }

  Future<void> eliminarPedido(String pedidoId) async {
    // Con RLS, un borrado no permitido no lanza error: no borra filas.
    final borrados =
        await _supabase.from('pedidos').delete().eq('id', pedidoId).select('id');
    if (borrados.isEmpty) {
      throw const PostgrestException(
        message: 'No tienes permiso para eliminar este pedido.',
        code: '42501',
      );
    }
  }

  /// Pagos del pedido, el más reciente primero (solo admin y recepción).
  Future<List<Pago>> obtenerPagos(String pedidoId) async {
    final data = await _supabase
        .from('pagos')
        .select()
        .eq('pedido_id', pedidoId)
        .order('created_at', ascending: false);
    return data.map(Pago.fromJson).toList();
  }

  Future<Pago> registrarPago({
    required String tallerId,
    required String pedidoId,
    required double monto,
    required TipoPago tipo,
    required MetodoPago metodo,
  }) async {
    final data = await _supabase
        .from('pagos')
        .insert({
          'taller_id': tallerId,
          'pedido_id': pedidoId,
          'monto': monto,
          'tipo': tipo.valor,
          'metodo': metodo.valor,
        })
        .select()
        .single();
    return Pago.fromJson(data);
  }

  // La columna fecha_entrega es de tipo date: solo yyyy-MM-dd
  static String? _fecha(DateTime? fecha) =>
      fecha?.toIso8601String().split('T').first;

  static String? _textoONulo(String? valor) {
    final limpio = valor?.trim() ?? '';
    return limpio.isEmpty ? null : limpio;
  }
}
