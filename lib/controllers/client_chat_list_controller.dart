import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/app_error.dart';
import '../core/busqueda.dart';
import '../models/cliente.dart';
import '../models/conversacion.dart';
import '../services/chat_service.dart';
import '../services/cliente_service.dart';

/// Lista de chats del cliente con los talleres que lo atienden, en
/// tiempo real.
///
/// Un cliente puede estar registrado en varios talleres (una fila de
/// clientes por taller enlazada a su cuenta); tiene un chat con cada uno.
/// Lo crea ClientMainView para mantener el contador de no leídos.
class ClientChatListController extends ChangeNotifier {
  ClientChatListController({
    ChatService? chatService,
    ClienteService? clienteService,
  })  : _chatService = chatService ?? ChatService(),
        _clienteService = clienteService ?? ClienteService();

  final ChatService _chatService;
  final ClienteService _clienteService;

  /// Mis registros como cliente, uno por taller (con su nombre).
  List<Cliente> registros = [];
  List<Conversacion> conversaciones = [];
  bool cargando = false;
  String? error;
  String busqueda = '';

  StreamSubscription<List<Conversacion>>? _suscripcion;
  bool _disposed = false;

  /// Registro (y nombre del taller) al que pertenece una conversación.
  Cliente? registroDe(Conversacion c) {
    for (final r in registros) {
      if (r.id == c.clienteId) return r;
    }
    return null;
  }

  String nombreTaller(Conversacion c) => registroDe(c)?.tallerNombre ?? 'Taller';

  /// Conversaciones que el cliente no eliminó de su lista (o que
  /// reaparecieron con un mensaje nuevo).
  List<Conversacion> get _activas =>
      conversaciones.where((c) => c.visiblePara(soyTaller: false)).toList();

  /// ¿Hay algún chat en la lista del cliente?
  bool get hayChats => _activas.isNotEmpty;

  int get totalNoLeidos =>
      _activas.fold(0, (suma, c) => suma + c.noLeidosCliente);

  /// Conversaciones filtradas por nombre del taller, la de actividad más
  /// reciente primero.
  List<Conversacion> get visibles {
    return _activas
        .where((c) => coincideBusqueda(busqueda, [nombreTaller(c)]))
        .toList()
      ..sort((a, b) => b.actividad.compareTo(a.actividad));
  }

  /// Talleres sin chat en la lista (para "Nuevo chat"): también los que el
  /// cliente eliminó, para poder volver a escribirles.
  List<Cliente> get talleresSinChat {
    final conChat = _activas.map((c) => c.clienteId).toSet();
    return registros.where((r) => !conChat.contains(r.id)).toList()
      ..sort((a, b) => (a.tallerNombre ?? '').compareTo(b.tallerNombre ?? ''));
  }

  Future<void> iniciar() async {
    cargando = true;
    error = null;
    _notificar();
    await recargarRegistros(forzar: true);
  }

  /// Vuelve a consultar en qué talleres está registrado el cliente y, si
  /// cambiaron (o [forzar]), reinicia la escucha de conversaciones.
  Future<void> recargarRegistros({bool forzar = false}) async {
    final antes = registros.map((r) => r.id).toSet();
    try {
      registros = await _clienteService.obtenerMisRegistros();
    } catch (e) {
      cargando = false;
      error = mensajeDeError(e);
      _notificar();
      return;
    }
    final ahora = registros.map((r) => r.id).toSet();
    if (forzar || _suscripcion == null || !setEquals(antes, ahora)) {
      await _escuchar();
    } else {
      _notificar();
    }
  }

  Future<void> _escuchar() async {
    await _suscripcion?.cancel();
    _suscripcion = _chatService
        .escucharConversacionesDeClientes(registros.map((r) => r.id).toList())
        .listen(
      (lista) {
        conversaciones = lista;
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

  void buscar(String texto) {
    busqueda = texto;
    _notificar();
  }

  /// Abre (o crea) la conversación con el taller de un registro.
  Future<({Conversacion? conversacion, String? error})> abrirConTaller(
    Cliente registro,
  ) async {
    try {
      final conversacion = await _chatService.obtenerOCrearConversacion(
        tallerId: registro.tallerId,
        clienteId: registro.id,
      );
      return (conversacion: conversacion, error: null);
    } catch (e) {
      return (conversacion: null, error: mensajeDeError(e));
    }
  }

  /// Quita el chat de la lista del cliente; el taller conserva el
  /// historial. Devuelve el error, o null si salió bien.
  Future<String?> eliminar(Conversacion conversacion) async {
    try {
      await _chatService.eliminarConversacionParaMi(conversacion.id);
      // Se oculta ya; la marca real llega después por tiempo real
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
