import 'package:flutter/foundation.dart';
import '../core/app_error.dart';
import '../models/cliente.dart';
import '../models/pedido.dart';
import '../models/prenda.dart';
import '../services/cliente_service.dart';
import '../services/pedido_service.dart';
import '../services/taller_service.dart';

/// Datos y guardado del formulario "Nuevo pedido".
class NuevoPedidoController extends ChangeNotifier {
  NuevoPedidoController({
    required this.tallerId,
    ClienteService? clienteService,
    TallerService? tallerService,
    PedidoService? pedidoService,
  })  : _clienteService = clienteService ?? ClienteService(),
        _tallerService = tallerService ?? TallerService(),
        _pedidoService = pedidoService ?? PedidoService();

  final String tallerId;
  final ClienteService _clienteService;
  final TallerService _tallerService;
  final PedidoService _pedidoService;

  List<Cliente> clientes = [];
  List<Prenda> prendas = [];

  /// Días mínimos de anticipación del taller para la fecha de entrega.
  int diasAnticipacion = 0;
  bool cargando = false;
  bool guardando = false;
  String? errorCarga;

  bool _disposed = false;

  Future<void> cargar() async {
    cargando = true;
    errorCarga = null;
    _notificar();
    try {
      final resultados = await Future.wait([
        _clienteService.obtenerClientes(tallerId),
        _tallerService.obtenerCatalogo(tallerId),
        _tallerService.diasAnticipacion(tallerId),
      ]);
      clientes = resultados[0] as List<Cliente>;
      prendas = resultados[1] as List<Prenda>;
      diasAnticipacion = resultados[2] as int;
    } catch (e) {
      errorCarga = mensajeDeError(e);
    } finally {
      cargando = false;
      _notificar();
    }
  }

  /// Precio sugerido al elegir una prenda del catálogo.
  double precioDe(String? prendaId) {
    if (prendaId == null) return 0;
    for (final p in prendas) {
      if (p.id == prendaId) return p.precioBase;
    }
    return 0;
  }

  /// Pedido creado por la última llamada exitosa a [crear].
  Pedido? creado;

  /// Crea el pedido. Devuelve null si salió bien (ver [creado]) o el
  /// mensaje de error.
  Future<String?> crear({
    required String clienteId,
    String? prendaId,
    required double precioTotal,
    DateTime? fechaEntrega,
    String? observaciones,
  }) async {
    guardando = true;
    _notificar();
    try {
      creado = await _pedidoService.crearPedido(
        tallerId: tallerId,
        clienteId: clienteId,
        prendaId: prendaId,
        precioTotal: precioTotal,
        fechaEntrega: fechaEntrega,
        observaciones: observaciones,
      );
      return null;
    } catch (e) {
      return mensajeDeError(e);
    } finally {
      guardando = false;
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
