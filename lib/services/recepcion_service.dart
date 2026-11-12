import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/pago.dart';
import '../models/pedido.dart';
import '../models/recepcion.dart';

/// Datos del mostrador: equipo, pedidos con saldo, caja del día y
/// asignación de trabajos.
class RecepcionService {
  RecepcionService({SupabaseClient? client}) : _cliente = client;

  final SupabaseClient? _cliente;
  SupabaseClient get _supabase => _cliente ?? Supabase.instance.client;

  /// Personal del taller con su nombre y rol.
  Future<List<MiembroTaller>> equipo(String tallerId) async {
    final filas = await _supabase
        .from('taller_members')
        .select('user_id, role, profiles(full_name)')
        .eq('taller_id', tallerId);
    final lista = filas.map(MiembroTaller.fromJson).toList()..sort((a, b) => a.nombre.compareTo(b.nombre));
    return lista;
  }

  /// Pedidos sin entregar, con lo que ya se pagó de cada uno.
  Future<List<PedidoMostrador>> pedidosActivos(String tallerId) async {
    final filas = await _supabase
        .from('pedidos')
        .select('*, clientes (nombre_completo), catalogo_prendas (nombre), pagos (monto)')
        .eq('taller_id', tallerId)
        .neq('estado', EstadoPedido.entregado.valor)
        .order('fecha_entrega', ascending: true, nullsFirst: false);
    return filas.map(PedidoMostrador.fromJson).toList();
  }

  /// Un pedido con lo pagado (para la entrega).
  Future<PedidoMostrador> pedido(String pedidoId) async {
    final fila = await _supabase
        .from('pedidos')
        .select('*, clientes (nombre_completo), catalogo_prendas (nombre), pagos (monto)')
        .eq('id', pedidoId)
        .single();
    return PedidoMostrador.fromJson(fila);
  }

  /// Cobros registrados en [dia].
  Future<List<CobroDelDia>> cobrosDelDia(String tallerId, DateTime dia) async {
    final desde = DateTime(dia.year, dia.month, dia.day);
    final hasta = desde.add(const Duration(days: 1));
    final filas = await _supabase
        .from('pagos')
        .select('monto, metodo, tipo, created_at, '
            'pedidos (observaciones, catalogo_prendas (nombre), clientes (nombre_completo))')
        .eq('taller_id', tallerId)
        .gte('created_at', desde.toUtc().toIso8601String())
        .lt('created_at', hasta.toUtc().toIso8601String())
        .order('created_at', ascending: false);
    return filas.map(CobroDelDia.fromJson).toList();
  }

  /// Guarda (o actualiza) el cierre de caja de [dia].
  Future<void> cerrarCaja(String tallerId, DateTime dia, TotalesCaja totales, {String? notas}) async {
    String fecha(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    await _supabase.from('cierres_caja').upsert({
      'taller_id': tallerId,
      'fecha': fecha(dia),
      'total': totales.total,
      'efectivo': totales.de(MetodoPago.efectivo),
      'transferencia': totales.de(MetodoPago.transferencia),
      'tarjeta': totales.de(MetodoPago.tarjeta),
      'otro': totales.de(MetodoPago.otro),
      'cobros': totales.cobros,
      if ((notas ?? '').trim().isNotEmpty) 'notas': notas!.trim(),
    }, onConflict: 'taller_id,fecha');
  }

  /// Últimos cierres de caja.
  Future<List<CierreCaja>> cierresRecientes(String tallerId, {int limite = 10}) async {
    final filas = await _supabase
        .from('cierres_caja')
        .select()
        .eq('taller_id', tallerId)
        .order('fecha', ascending: false)
        .limit(limite);
    return filas.map(CierreCaja.fromJson).toList();
  }

  /// Asigna (o quita, con null) el sastre de un pedido.
  Future<void> asignarSastre(String pedidoId, String? usuarioId) async {
    await _supabase.from('pedidos').update({'sastre_id': usuarioId}).eq('id', pedidoId);
  }
}
