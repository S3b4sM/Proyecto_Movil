import 'package:flutter/foundation.dart';
import '../core/app_error.dart';
import '../models/pedido.dart';
import '../services/pedido_service.dart';

/// Estado de la pantalla Pedidos: lista completa con filtro por estado
/// y búsqueda.
class TailorOrdersController extends ChangeNotifier {
  TailorOrdersController({
    required this.tallerId,
    PedidoService? pedidoService,
    DateTime Function()? reloj,
  })  : _pedidoService = pedidoService ?? PedidoService(),
        _reloj = reloj ?? DateTime.now;

  final String tallerId;
  final PedidoService _pedidoService;
  final DateTime Function() _reloj;

  List<Pedido> pedidos = [];
  bool cargando = false;
  String? errorCarga;

  /// null = todos los estados.
  EstadoPedido? filtro;

  /// Solo los pedidos sin entregar (filtro "Activos"); excluye [filtro].
  bool soloActivos = false;
  String busqueda = '';

  bool _disposed = false;

  DateTime get ahora => _reloj();

  int contar(EstadoPedido? estado) => estado == null
      ? pedidos.length
      : pedidos.where((p) => p.estado == estado).length;

  int get contarActivos => pedidos.where((p) => p.activo).length;

  /// Pedidos filtrados y ordenados: primero los activos por fecha de
  /// entrega (los sin fecha al final) y después los entregados, del más
  /// reciente al más antiguo.
  List<Pedido> get visibles {
    final texto = busqueda.trim().toLowerCase();
    final lista = pedidos.where((p) {
      if (soloActivos && !p.activo) return false;
      if (filtro != null && p.estado != filtro) return false;
      if (texto.isEmpty) return true;
      return (p.clienteNombre ?? '').toLowerCase().contains(texto) ||
          (p.prendaNombre ?? '').toLowerCase().contains(texto) ||
          (p.observaciones ?? '').toLowerCase().contains(texto);
    }).toList();

    lista.sort((a, b) {
      if (a.activo != b.activo) return a.activo ? -1 : 1;
      if (!a.activo) return b.createdAt.compareTo(a.createdAt);
      final fa = a.fechaEntrega, fb = b.fechaEntrega;
      if (fa == null && fb == null) return b.createdAt.compareTo(a.createdAt);
      if (fa == null) return 1;
      if (fb == null) return -1;
      return fa.compareTo(fb);
    });
    return lista;
  }

  Future<void> cargar() async {
    cargando = true;
    errorCarga = null;
    _notificar();
    try {
      pedidos = await _pedidoService.obtenerPedidos(tallerId);
    } catch (e) {
      errorCarga = mensajeDeError(e);
    } finally {
      cargando = false;
      _notificar();
    }
  }

  void cambiarFiltro(EstadoPedido? estado) {
    filtro = estado;
    soloActivos = false;
    _notificar();
  }

  void verActivos() {
    filtro = null;
    soloActivos = true;
    _notificar();
  }

  void buscar(String texto) {
    busqueda = texto;
    _notificar();
  }

  /// Refleja un pedido creado o editado en otra pantalla sin recargar.
  void actualizarLocal(Pedido pedido) {
    final i = pedidos.indexWhere((p) => p.id == pedido.id);
    if (i == -1) {
      pedidos = [pedido, ...pedidos];
    } else {
      pedidos = [...pedidos]..[i] = pedido;
    }
    _notificar();
  }

  void quitarLocal(String pedidoId) {
    pedidos = pedidos.where((p) => p.id != pedidoId).toList();
    _notificar();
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
