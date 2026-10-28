import 'package:flutter/foundation.dart';
import '../core/app_error.dart';
import '../models/cliente.dart';
import '../models/usuario.dart';
import '../services/cliente_service.dart';
import '../services/medidas_service.dart';

/// Filtro de la lista de clientes según sus medidas.
enum FiltroClientes { todos, conMedidas, sinMedidas }

/// Estado de la pestaña Clientes del taller: lista con búsqueda, cuántas
/// fichas de medidas tiene cada uno y alta/edición/baja de clientes.
///
/// Las acciones devuelven null si salieron bien o el mensaje de error.
class TailorClientesController extends ChangeNotifier {
  TailorClientesController({
    required this.tallerId,
    required this.rol,
    ClienteService? clienteService,
    MedidasService? medidasService,
  })  : _clienteService = clienteService ?? ClienteService(),
        _medidasService = medidasService ?? MedidasService();

  final String tallerId;
  final AppRole rol;
  final ClienteService _clienteService;
  final MedidasService _medidasService;

  List<Cliente> clientes = [];
  Map<String, int> _fichas = {};
  bool cargando = false;
  bool guardando = false;
  String? errorCarga;
  String busqueda = '';
  FiltroClientes filtro = FiltroClientes.todos;

  /// Cliente creado o editado por la última llamada exitosa a [guardar].
  Cliente? ultimoGuardado;

  bool _disposed = false;

  /// Igual que las políticas RLS: solo admin y recepción eliminan.
  bool get puedeEliminar => rol == AppRole.admin || rol == AppRole.receptionist;

  int fichasDe(Cliente c) => _fichas[c.id] ?? 0;

  int contar(FiltroClientes f) => switch (f) {
        FiltroClientes.todos => clientes.length,
        FiltroClientes.conMedidas => clientes.where((c) => fichasDe(c) > 0).length,
        FiltroClientes.sinMedidas => clientes.where((c) => fichasDe(c) == 0).length,
      };

  /// Clientes filtrados por búsqueda (nombre, correo o teléfono) y medidas.
  List<Cliente> get visibles {
    final texto = busqueda.trim().toLowerCase();
    return clientes.where((c) {
      if (filtro == FiltroClientes.conMedidas && fichasDe(c) == 0) return false;
      if (filtro == FiltroClientes.sinMedidas && fichasDe(c) > 0) return false;
      if (texto.isEmpty) return true;
      return c.nombreCompleto.toLowerCase().contains(texto) ||
          (c.email ?? '').toLowerCase().contains(texto) ||
          (c.telefono ?? '').contains(texto);
    }).toList();
  }

  Future<void> cargar() async {
    cargando = true;
    errorCarga = null;
    _notificar();
    try {
      clientes = await _clienteService.obtenerClientes(tallerId);
      _fichas = await _medidasService.contarPorCliente(clientes);
    } catch (e) {
      errorCarga = mensajeDeError(e);
    } finally {
      cargando = false;
      _notificar();
    }
  }

  /// Vuelve a contar las fichas (tras editar medidas de un cliente).
  Future<void> recontarFichas() async {
    try {
      _fichas = await _medidasService.contarPorCliente(clientes);
      _notificar();
    } catch (_) {
      // El conteo es informativo; se corrige en la próxima carga
    }
  }

  void buscar(String texto) {
    busqueda = texto;
    _notificar();
  }

  void cambiarFiltro(FiltroClientes f) {
    filtro = f;
    _notificar();
  }

  /// Crea ([existente] null) o actualiza un cliente. Devuelve el error, o
  /// null; el cliente guardado queda en [ultimoGuardado].
  Future<String?> guardar({
    Cliente? existente,
    required String nombreCompleto,
    String? email,
    String? telefono,
  }) =>
      _ejecutar(() async {
        if (existente == null) {
          ultimoGuardado = await _clienteService.crear(
            tallerId: tallerId,
            nombreCompleto: nombreCompleto,
            email: email,
            telefono: telefono,
          );
          clientes = [...clientes, ultimoGuardado!]
            ..sort((a, b) => a.nombreCompleto
                .toLowerCase()
                .compareTo(b.nombreCompleto.toLowerCase()));
        } else {
          ultimoGuardado = await _clienteService.actualizar(
            existente.id,
            nombreCompleto: nombreCompleto,
            email: email,
            telefono: telefono,
          );
          clientes = [
            for (final c in clientes) c.id == existente.id ? ultimoGuardado! : c,
          ];
        }
        // El enlace con una cuenta puede traer fichas del cliente
        _fichas = await _medidasService.contarPorCliente(clientes);
      });


  Future<String?> eliminar(Cliente cliente) => _ejecutar(() async {
        await _clienteService.eliminar(cliente.id);
        clientes = clientes.where((c) => c.id != cliente.id).toList();
        _fichas.remove(cliente.id);
      });

  Future<String?> _ejecutar(Future<void> Function() accion) async {
    guardando = true;
    _notificar();
    try {
      await accion();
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
