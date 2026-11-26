import 'package:flutter/foundation.dart';
import '../core/app_error.dart';
import '../models/cliente.dart';
import '../models/pedido.dart';
import '../models/prenda.dart';
import '../services/catalogo_service.dart';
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
    CatalogoService? catalogoService,
  })  : _clienteService = clienteService ?? ClienteService(),
        _tallerService = tallerService ?? TallerService(),
        _pedidoService = pedidoService ?? PedidoService(),
        _catalogoServiceInyectado = catalogoService;

  final String tallerId;
  final ClienteService _clienteService;
  final TallerService _tallerService;
  final PedidoService _pedidoService;
  final CatalogoService? _catalogoServiceInyectado;
  CatalogoService? _catalogoCreado;
  CatalogoService get _catalogoService => _catalogoServiceInyectado ?? (_catalogoCreado ??= CatalogoService());

  /// Prendas y servicios comunes que se ofrecen aunque el taller todavía
  /// no los tenga en su catálogo (se agregan al guardar el pedido).
  static const List<String> prendasComunes = [
    'Arreglo o ajuste',
    'Blusa',
    'Camisa',
    'Chaleco',
    'Dobladillo',
    'Falda',
    'Pantalón',
    'Saco',
    'Traje',
    'Uniforme',
    'Vestido',
  ];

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

  /// Las prendas comunes que aún no están en el catálogo del taller.
  List<String> get comunesDisponibles {
    final enCatalogo = {for (final p in prendas) p.nombre.trim().toLowerCase()};
    return [for (final n in prendasComunes) if (!enCatalogo.contains(n.toLowerCase())) n];
  }

  /// Nombres (en minúscula) que ya están en la lista de prendas.
  Set<String> get nombresUsados => {
        for (final p in prendas) p.nombre.trim().toLowerCase(),
        for (final n in prendasComunes) n.toLowerCase(),
      };

  /// Prenda o servicio agregado por la última llamada exitosa a
  /// [agregarPrenda].
  Prenda? agregada;

  /// Agrega una prenda o servicio al catálogo del taller, con su precio.
  /// Devuelve null si salió bien (ver [agregada]) o el mensaje de error.
  Future<String?> agregarPrenda(String nombre, double precio) async {
    guardando = true;
    _notificar();
    try {
      agregada = await _crearEnCatalogo(nombre, precio);
      return null;
    } catch (e) {
      return mensajeDeError(e);
    } finally {
      guardando = false;
      _notificar();
    }
  }

  Future<Prenda> _crearEnCatalogo(String nombre, double precio) async {
    final prenda = await _catalogoService.crear(
      tallerId: tallerId,
      nombre: nombre,
      tipo: Prenda.tipoServicio,
      precioBase: precio,
    );
    prendas = [...prendas, prenda]
      ..sort((a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()));
    return prenda;
  }

  /// Pedido creado por la última llamada exitosa a [crear].
  Pedido? creado;

  /// Crea el pedido. Con [prendaComun] (una de [prendasComunes] que el
  /// taller aún no tiene) primero la agrega a su catálogo con el precio del
  /// pedido. Devuelve null si salió bien (ver [creado]) o el mensaje de error.
  Future<String?> crear({
    required String clienteId,
    String? prendaId,
    String? prendaComun,
    required double precioTotal,
    DateTime? fechaEntrega,
    String? observaciones,
  }) async {
    guardando = true;
    _notificar();
    try {
      if (prendaId == null && prendaComun != null) {
        prendaId = (await _crearEnCatalogo(prendaComun, precioTotal)).id;
      }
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
