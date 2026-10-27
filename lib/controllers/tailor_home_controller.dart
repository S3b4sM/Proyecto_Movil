import 'package:flutter/foundation.dart';
import '../core/app_error.dart';
import '../models/pedido.dart';
import '../models/taller.dart';
import '../services/auth_service.dart';
import '../services/pedido_service.dart';
import '../services/taller_service.dart';

/// Estado de la pantalla de Inicio del sastre: resumen del taller y
/// próximas entregas.
class TailorHomeController extends ChangeNotifier {
  TailorHomeController({
    required this.tallerId,
    TallerService? tallerService,
    PedidoService? pedidoService,
    AuthService? authService,
    DateTime Function()? reloj,
  })  : _tallerService = tallerService ?? TallerService(),
        _pedidoService = pedidoService ?? PedidoService(),
        _authService = authService ?? AuthService(),
        _reloj = reloj ?? DateTime.now;

  final String tallerId;
  final TallerService _tallerService;
  final PedidoService _pedidoService;
  final AuthService _authService;
  final DateTime Function() _reloj;

  /// Cuántas entregas se muestran en el inicio.
  static const int maxProximasEntregas = 5;

  Taller? taller;
  List<Pedido> pedidos = [];
  bool cargando = false;
  String? errorCarga;

  bool _disposed = false;

  DateTime get ahora => _reloj();

  /// Primer nombre del usuario, tomado del registro.
  String? get nombreUsuario {
    final completo =
        _authService.currentUser?.userMetadata?['full_name'] as String?;
    final limpio = completo?.trim() ?? '';
    return limpio.isEmpty ? null : limpio.split(RegExp(r'\s+')).first;
  }

  int contar(EstadoPedido estado) =>
      pedidos.where((p) => p.estado == estado).length;

  /// Pedidos sin entregar con fecha, del más urgente al más lejano
  /// (los atrasados primero).
  List<Pedido> get proximasEntregas {
    final hoy = ahora;
    final conFecha = pedidos
        .where((p) => p.activo && p.fechaEntrega != null)
        .toList()
      ..sort((a, b) =>
          a.diasParaEntrega(hoy)!.compareTo(b.diasParaEntrega(hoy)!));
    return conFecha.take(maxProximasEntregas).toList();
  }

  /// Pedidos activos que no tienen fecha de entrega asignada.
  int get activosSinFecha =>
      pedidos.where((p) => p.activo && p.fechaEntrega == null).length;

  Future<void> cargar() async {
    cargando = true;
    errorCarga = null;
    _notificar();

    try {
      final resultados = await Future.wait([
        _tallerService.obtenerTaller(tallerId),
        _pedidoService.obtenerPedidos(tallerId),
      ]);
      taller = resultados[0] as Taller;
      pedidos = resultados[1] as List<Pedido>;
    } catch (e) {
      errorCarga = mensajeDeError(e);
    } finally {
      cargando = false;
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
