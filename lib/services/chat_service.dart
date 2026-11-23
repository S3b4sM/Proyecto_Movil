import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/imagenes.dart';
import '../models/conversacion.dart';

/// Acceso a las tablas conversaciones y mensajes, con actualizaciones en
/// tiempo real (Supabase Realtime, respetando RLS).
class ChatService {
  ChatService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  /// Usuario actual: solo puede eliminar los mensajes que escribió.
  String? get miId => _supabase.auth.currentUser?.id;

  /// Conversaciones del taller; emite de nuevo con cada cambio.
  Stream<List<Conversacion>> escucharConversaciones(String tallerId) {
    return _supabase
        .from('conversaciones')
        .stream(primaryKey: ['id'])
        .eq('taller_id', tallerId)
        .map((filas) => filas.map(Conversacion.fromJson).toList());
  }

  /// Vista del cliente: conversaciones de sus registros en los talleres;
  /// emite de nuevo con cada cambio.
  Stream<List<Conversacion>> escucharConversacionesDeClientes(
    List<String> clienteIds,
  ) {
    if (clienteIds.isEmpty) return Stream.value(const []);
    return _supabase
        .from('conversaciones')
        .stream(primaryKey: ['id'])
        .inFilter('cliente_id', clienteIds)
        .map((filas) => filas.map(Conversacion.fromJson).toList());
  }

  /// Mensajes de una conversación en orden cronológico; emite de nuevo
  /// con cada mensaje.
  Stream<List<Mensaje>> escucharMensajes(String conversacionId) {
    return _supabase
        .from('mensajes')
        .stream(primaryKey: ['id'])
        .eq('conversacion_id', conversacionId)
        .order('created_at', ascending: true)
        .map((filas) => filas.map(Mensaje.fromJson).toList());
  }

  /// Devuelve la conversación con el cliente, creándola si no existe.
  Future<Conversacion> obtenerOCrearConversacion({
    required String tallerId,
    required String clienteId,
  }) async {
    final existente = await _supabase
        .from('conversaciones')
        .select()
        .eq('taller_id', tallerId)
        .eq('cliente_id', clienteId)
        .maybeSingle();
    if (existente != null) return Conversacion.fromJson(existente);

    final nueva = await _supabase
        .from('conversaciones')
        .insert({'taller_id': tallerId, 'cliente_id': clienteId})
        .select()
        .single();
    return Conversacion.fromJson(nueva);
  }

  /// El cliente abre el chat con cualquier taller (por ejemplo desde el
  /// mapa), aunque aún no haya hecho pedidos ahí: su registro en el taller
  /// se crea si hace falta (RPC mi_registro_en_taller).
  Future<Conversacion> conversacionConTaller(String tallerId) async {
    final clienteId =
        await _supabase.rpc<String>('mi_registro_en_taller', params: {'p_taller_id': tallerId});
    return obtenerOCrearConversacion(tallerId: tallerId, clienteId: clienteId);
  }

  /// El servidor completa autor, lado (taller/cliente) y hora.
  Future<void> enviarMensaje({
    required String conversacionId,
    required String tallerId,
    required String contenido,
  }) async {
    await _supabase.from('mensajes').insert({
      'conversacion_id': conversacionId,
      'taller_id': tallerId,
      'contenido': contenido,
    });
  }

  /// Sube una foto a la carpeta de la conversación en el bucket chat_fotos
  /// y la envía como mensaje.
  /// [texto] es una descripción opcional.
  Future<void> enviarFoto({
    required String conversacionId,
    required String tallerId,
    required Uint8List bytes,
    required String extension,
    String? texto,
  }) async {
    final ext = extension.toLowerCase().replaceAll('.', '');
    final ruta = '$conversacionId/${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _supabase.storage.from('chat_fotos').uploadBinary(
          ruta,
          bytes,
          fileOptions: FileOptions(contentType: tipoImagen(ext), upsert: false),
        );
    final url = _supabase.storage.from('chat_fotos').getPublicUrl(ruta);
    final descripcion = texto?.trim() ?? '';
    await _supabase.from('mensajes').insert({
      'conversacion_id': conversacionId,
      'taller_id': tallerId,
      'contenido': descripcion.isEmpty ? Mensaje.textoFoto : descripcion,
      'imagen_url': url,
    });
  }

  /// El taller le pide al cliente que se tome unas medidas ([claves] del
  /// catálogo). [texto] es el mensaje que se ve en el chat.
  Future<void> pedirMedidas({
    required String conversacionId,
    required String tallerId,
    required List<String> claves,
    required String texto,
  }) async {
    await _supabase.from('mensajes').insert({
      'conversacion_id': conversacionId,
      'taller_id': tallerId,
      'contenido': texto,
      'medidas_pedidas': claves,
    });
  }

  /// El cliente le envía al taller una copia de una de sus fichas.
  Future<void> enviarMedidas({
    required String conversacionId,
    required String tallerId,
    required MedidasEnviadas medidas,
    required String texto,
  }) async {
    await _supabase.from('mensajes').insert({
      'conversacion_id': conversacionId,
      'taller_id': tallerId,
      'contenido': texto,
      'medidas_enviadas': medidas.toJson(),
    });
  }

  /// Elimina un mensaje propio para todos y borra su foto del bucket.
  Future<void> eliminarMensaje(String mensajeId) async {
    final url = await _supabase.rpc<String?>('eliminar_mensaje', params: {
      'p_mensaje_id': mensajeId,
    });
    final ruta = url == null ? null : rutaEnBucket(url, 'chat_fotos');
    if (ruta == null) return;
    try {
      await _supabase.storage.from('chat_fotos').remove([ruta]);
    } catch (_) {
      // El mensaje ya no muestra la foto; el archivo suelto no es crítico
    }
  }

  Future<void> marcarLeida(String conversacionId) async {
    await _supabase.rpc('marcar_conversacion_leida', params: {
      'p_conversacion_id': conversacionId,
    });
  }

  /// Quita el chat de la lista de quien llama (taller o cliente) sin
  /// borrarlo para la otra parte. Si llega un mensaje nuevo, reaparece
  /// solo con lo nuevo (RPC eliminar_conversacion_para_mi).
  Future<void> eliminarConversacionParaMi(String conversacionId) async {
    await _supabase.rpc('eliminar_conversacion_para_mi', params: {
      'p_conversacion_id': conversacionId,
    });
  }

  /// Borra la conversación y sus mensajes para las dos partes. Solo admin
  /// o recepción (política RLS). La app usa [eliminarConversacionParaMi].
  Future<void> eliminarConversacion(String conversacionId) async {
    // Con RLS, un borrado no permitido no lanza error: no borra filas.
    final borradas = await _supabase
        .from('conversaciones')
        .delete()
        .eq('id', conversacionId)
        .select('id');
    if (borradas.isEmpty) {
      throw const PostgrestException(
        message: 'No tienes permiso para eliminar esta conversación.',
        code: '42501',
      );
    }
  }
}
