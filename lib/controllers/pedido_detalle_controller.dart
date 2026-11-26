import 'package:flutter/foundation.dart';
import '../core/app_error.dart';
import '../models/pago.dart';
import '../models/pedido.dart';
import '../models/usuario.dart';
import '../services/pedido_service.dart';

/// Estado y acciones del detalle de un pedido. Las acciones devuelven
/// null si salieron bien o el mensaje de error para mostrarlo.
class PedidoDetalleController extends ChangeNotifier {
  PedidoDetalleController({
    required this.pedido,
    required this.rol,
    PedidoService? pedidoService,
  }) : _pedidoService = pedidoService ?? PedidoService();

  Pedido pedido;
  final AppRole rol;
  final PedidoService _pedidoService;

  List<Pago> pagos = [];
  bool cargandoPagos = false;
  String? errorPagos;

  /// Hay una acción en curso (estado, edición, pago o borrado).
  bool procesando = false;

  bool _disposed = false;

  /// Pagos y saldos: solo admin y recepción (igual que las políticas RLS).
  bool get puedeVerFinanzas =>
      rol == AppRole.admin || rol == AppRole.receptionist;

  /// Igual que las políticas RLS: admin y recepción eliminan cualquier
  /// pedido; el sastre, los que aún no están terminados.
  bool get puedeEliminar =>
      puedeVerFinanzas ||
      pedido.estado == EstadoPedido.pendiente ||
      pedido.estado == EstadoPedido.enProceso;

  double get totalPagado => pagos.fold(0, (suma, p) => suma + p.monto);

  double get saldo {
    final pendiente = pedido.precioTotal - totalPagado;
    return pendiente < 0 ? 0 : pendiente;
  }

  /// Fracción pagada entre 0 y 1 (para la barra de progreso).
  double get progresoPago {
    if (pedido.precioTotal <= 0) return totalPagado > 0 ? 1 : 0;
    return (totalPagado / pedido.precioTotal).clamp(0, 1).toDouble();
  }

  Future<void> cargarPagos() async {
    if (!puedeVerFinanzas) return;
    cargandoPagos = true;
    errorPagos = null;
    _notificar();
    try {
      pagos = await _pedidoService.obtenerPagos(pedido.id);
    } catch (e) {
      errorPagos = mensajeDeError(e);
    } finally {
      cargandoPagos = false;
      _notificar();
    }
  }

  Future<String?> avanzarEstado() {
    final siguiente = pedido.estado.siguiente;
    if (siguiente == null) return Future.value('El pedido ya fue entregado.');
    return cambiarEstado(siguiente);
  }

  Future<String?> cambiarEstado(EstadoPedido estado) => _ejecutar(() async {
        pedido = await _pedidoService.cambiarEstado(pedido.id, estado);
      });

  Future<String?> actualizar({
    required double precioTotal,
    DateTime? fechaEntrega,
    String? observaciones,
  }) =>
      _ejecutar(() async {
        pedido = await _pedidoService.actualizarPedido(
          pedido.id,
          precioTotal: precioTotal,
          fechaEntrega: fechaEntrega,
          observaciones: observaciones,
        );
      });

  Future<String?> registrarPago({
    required double monto,
    required TipoPago tipo,
    required MetodoPago metodo,
  }) =>
      _ejecutar(() async {
        final pago = await _pedidoService.registrarPago(
          tallerId: pedido.tallerId,
          pedidoId: pedido.id,
          monto: monto,
          tipo: tipo,
          metodo: metodo,
        );
        pagos = [pago, ...pagos];
      });

  Future<String?> eliminar() => _ejecutar(
        () => _pedidoService.eliminarPedido(pedido.id),
      );

  Future<String?> _ejecutar(Future<void> Function() accion) async {
    procesando = true;
    _notificar();
    try {
      await accion();
      return null;
    } catch (e) {
      return mensajeDeError(e);
    } finally {
      procesando = false;
      _notificar();
    }
  }

  void _notificar() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
