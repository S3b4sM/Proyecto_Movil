import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/app_error.dart';
import '../models/conversacion.dart';
import '../services/chat_service.dart';

/// Una conversación abierta: mensajes en tiempo real y envío. La usan
/// tanto el personal del taller como el cliente.
class ChatController extends ChangeNotifier {
  ChatController({
    required this.conversacion,
    this.soyTaller = true,
    ChatService? chatService,
  }) : _chatService = chatService ?? ChatService();

  final Conversacion conversacion;

  /// Lado de quien mira: el personal del taller (true) o el cliente.
  final bool soyTaller;
  final ChatService _chatService;

  List<Mensaje> mensajes = [];
  bool cargando = true;
  bool enviando = false;
  String? error;

  StreamSubscription<List<Mensaje>>? _suscripcion;
  bool _disposed = false;

  void iniciar() {
    _suscripcion = _chatService.escucharMensajes(conversacion.id).listen(
      (lista) {
        final primeraCarga = cargando;
        final hayNuevosDelOtroLado = lista.length > mensajes.length &&
            lista.skip(mensajes.length).any((m) => !esPropio(m));
        mensajes = lista;
        cargando = false;
        error = null;
        _notificar();
        // Estando en la conversación, lo que llega ya está leído
        final pendientes = primeraCarga &&
            conversacion.noLeidosPara(soyTaller: soyTaller) > 0;
        if (hayNuevosDelOtroLado || pendientes) _marcarLeida();
      },
      onError: (Object e) {
        cargando = false;
        error = mensajeDeError(e);
        _notificar();
      },
    );
  }

  /// true si el mensaje lo escribió el lado de quien mira.
  bool esPropio(Mensaje mensaje) => mensaje.deTaller == soyTaller;

  /// Envía un mensaje. Devuelve null si salió bien o el mensaje de error.
  Future<String?> enviar(String texto) async {
    final limpio = texto.trim();
    if (limpio.isEmpty || enviando) return null;
    if (limpio.length > 2000) return 'El mensaje es demasiado largo.';

    enviando = true;
    _notificar();
    try {
      await _chatService.enviarMensaje(
        conversacionId: conversacion.id,
        tallerId: conversacion.tallerId,
        contenido: limpio,
      );
      return null;
    } catch (e) {
      return mensajeDeError(e);
    } finally {
      enviando = false;
      _notificar();
    }
  }

  Future<void> _marcarLeida() async {
    try {
      await _chatService.marcarLeida(conversacion.id);
    } catch (_) {
      // No es crítico: el contador se corrige la próxima vez que se abra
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
