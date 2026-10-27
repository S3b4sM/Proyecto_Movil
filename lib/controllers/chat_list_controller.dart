import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/app_error.dart';
import '../models/cliente.dart';
import '../models/conversacion.dart';
import '../models/usuario.dart';
import '../services/chat_service.dart';
import '../services/cliente_service.dart';

/// Lista de conversaciones del taller en tiempo real.
///
/// Vive mientras el sastre usa la app (la crea TailorMainView), así el
/// contador de no leídos de la barra inferior está siempre al día.
class ChatListController extends ChangeNotifier {
  ChatListController({
    required this.tallerId,
    required this.rol,
    ChatService? chatService,
    ClienteService? clienteService,
  })  : _chatService = chatService ?? ChatService(),
        _clienteService = clienteService ?? ClienteService();

  final String tallerId;
  final AppRole rol;
  final ChatService _chatService;
  final ClienteService _clienteService;

  List<Conversacion> conversaciones = [];
  Map<String, Cliente> _clientes = {};
  bool cargando = false;
  String? error;
  String busqueda = '';

  StreamSubscription<List<Conversacion>>? _suscripcion;
  bool _disposed = false;

  bool get puedeEliminar => rol == AppRole.admin || rol == AppRole.receptionist;

  List<Cliente> get clientes =>
      _clientes.values.toList()..sort((a, b) => a.nombreCompleto.compareTo(b.nombreCompleto));

  Cliente? clienteDe(Conversacion c) => _clientes[c.clienteId];

  int get totalNoLeidos =>
      conversaciones.fold(0, (suma, c) => suma + c.noLeidosTaller);

  /// Conversaciones filtradas por nombre, la de actividad más reciente
  /// primero.
  List<Conversacion> get visibles {
    final texto = busqueda.trim().toLowerCase();
    final lista = conversaciones.where((c) {
      if (texto.isEmpty) return true;
      final nombre = clienteDe(c)?.nombreCompleto.toLowerCase() ?? '';
      return nombre.contains(texto);
    }).toList()
      ..sort((a, b) => b.actividad.compareTo(a.actividad));
    return lista;
  }

  Future<void> iniciar() async {
    cargando = true;
    error = null;
    _notificar();

    await recargarClientes();
    await _suscripcion?.cancel();
    _suscripcion = _chatService.escucharConversaciones(tallerId).listen(
      (lista) async {
        conversaciones = lista;
        // Conversación con un cliente que aún no conocemos (recién creado)
        if (lista.any((c) => !_clientes.containsKey(c.clienteId))) {
          await recargarClientes();
        }
        cargando = false;
        error = null;
        _notificar();
      },
      onError: (Object e) {
        cargando = false;
        error = mensajeDeError(e);
        _notificar();
      },
    );
  }

  Future<void> recargarClientes() async {
    try {
      final lista = await _clienteService.obtenerClientes(tallerId);
      _clientes = {for (final c in lista) c.id: c};
    } catch (e) {
      error = mensajeDeError(e);
    }
    _notificar();
  }

  void buscar(String texto) {
    busqueda = texto;
    _notificar();
  }

  /// Abre (o crea) la conversación con un cliente.
  Future<({Conversacion? conversacion, String? error})> abrirConCliente(
    String clienteId,
  ) async {
    try {
      final conversacion = await _chatService.obtenerOCrearConversacion(
        tallerId: tallerId,
        clienteId: clienteId,
      );
      if (!_clientes.containsKey(clienteId)) await recargarClientes();
      return (conversacion: conversacion, error: null);
    } catch (e) {
      return (conversacion: null, error: mensajeDeError(e));
    }
  }

  Future<String?> eliminar(Conversacion conversacion) async {
    try {
      await _chatService.eliminarConversacion(conversacion.id);
      conversaciones =
          conversaciones.where((c) => c.id != conversacion.id).toList();
      _notificar();
      return null;
    } catch (e) {
      return mensajeDeError(e);
    }
  }

  void _notificar() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _suscripcion?.cancel();
    super.dispose();
  }
}
