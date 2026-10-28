import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

class ChatView extends StatefulWidget {
  final dynamic conversacion; // Tu modelo Conversacion
  final bool soyTaller;
  final String titulo;
  final String subtitulo;
  final String iniciales;
  final String? aviso;

  const ChatView({
    super.key,
    required this.conversacion,
    required this.soyTaller,
    required this.titulo,
    required this.subtitulo,
    required this.iniciales,
    this.aviso,
  });

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final _supabase = Supabase.instance.client;
  final _mensajeController = TextEditingController();
  final Color _primaryGreen = const Color(0xFF1A4331);
  bool _isSending = false;

  @override
  void dispose() {
    _mensajeController.dispose();
    super.dispose();
  }

  /// Lógica central para evitar conflictos Admin/Sastre.
  /// Define si la burbuja de chat va a la derecha (mío) o izquierda (el otro).
  bool _esMensajeMio(String emisorId, String clienteId) {
    if (widget.soyTaller) {
      // Si soy la app del Sastre/Admin, el mensaje es "nuestro" si NO lo envió el cliente.
      return emisorId != clienteId;
    } else {
      // Si soy la app del Cliente, el mensaje es "mío" solo si lo envié yo.
      final miId = _supabase.auth.currentUser?.id;
      return emisorId == miId;
    }
  }

  Future<void> _enviarMensaje() async {
    final texto = _mensajeController.text.trim();
    if (texto.isEmpty) return;

    final user = _supabase.auth.currentUser;
    if (user == null) return;

    setState(() => _isSending = true);
    _mensajeController.clear(); // Limpiamos rápido para buena UX

    try {
      // 1. Insertar el mensaje en la tabla
      await _supabase.from('mensajes').insert({
        'conversacion_id': widget.conversacion.id,
        'emisor_id': user.id,
        'contenido': texto,
        'leido': false,
      });

      // 2. Actualizar la conversación para que suba en la lista de chats
      await _supabase.from('conversaciones').update({
        'ultimo_mensaje': texto,
        'actividad': DateTime.now().toIso8601String(),
        // Incrementamos el contador de no leídos para la otra parte
        if (widget.soyTaller) 'no_leidos_cliente': 1,
        if (!widget.soyTaller) 'no_leidos_taller': 1,
      }).eq('id', widget.conversacion.id);
      
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al enviar: $e'), backgroundColor: Colors.red),
        );
        // Si falla, devolvemos el texto al input
        _mensajeController.text = texto; 
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Asumimos que tu modelo 'conversacion' tiene la propiedad 'clienteId'
    // Si tu modelo lo llama diferente, ajusta esta variable.
    final String clienteId = widget.conversacion.clienteId ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        shadowColor: Colors.black.withOpacity(0.1),
        titleSpacing: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: _primaryGreen.withOpacity(0.1),
              child: Text(
                widget.iniciales,
                style: TextStyle(color: _primaryGreen, fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.titulo,
                    style: const TextStyle(color: Colors.black87, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    widget.subtitulo,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          if (widget.aviso != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              color: const Color(0xFFFEF3C7), // Amarillo suave
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: Color(0xFFB45309), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.aviso!,
                      style: const TextStyle(color: Color(0xFFB45309), fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          
          Expanded(
            // AQUÍ OCURRE LA MAGIA DEL TIEMPO REAL
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: _supabase
                  .from('mensajes')
                  .stream(primaryKey: ['id'])
                  .eq('conversacion_id', widget.conversacion.id)
                  .order('created_at', ascending: false), // false para que el más nuevo salga abajo en el reverse ListView
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }
                
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(child: CircularProgressIndicator(color: _primaryGreen));
                }

                final mensajes = snapshot.data ?? [];

                if (mensajes.isEmpty) {
                  return const Center(
                    child: Text(
                      'No hay mensajes aún. Escribe para empezar.',
                      style: TextStyle(color: Colors.grey),
                    ),
                  );
                }

                return ListView.builder(
                  reverse: true, // Empieza desde abajo
                  padding: const EdgeInsets.all(16),
                  itemCount: mensajes.length,
                  itemBuilder: (context, index) {
                    final msg = mensajes[index];
                    final esMio = _esMensajeMio(msg['emisor_id'], clienteId);
                    final fecha = DateTime.parse(msg['created_at']).toLocal();
                    final horaString = DateFormat('hh:mm a').format(fecha);

                    return _buildBurbujaMensaje(
                      contenido: msg['contenido'],
                      hora: horaString,
                      esMio: esMio,
                    );
                  },
                );
              },
            ),
          ),
          _buildAreaEntrada(),
        ],
      ),
    );
  }

  Widget _buildBurbujaMensaje({required String contenido, required String hora, required bool esMio}) {
    return Align(
      alignment: esMio ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: esMio ? _primaryGreen : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(esMio ? 16 : 4),
            bottomRight: Radius.circular(esMio ? 4 : 16),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: esMio ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              contenido,
              style: TextStyle(
                color: esMio ? Colors.white : Colors.black87,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              hora,
              style: TextStyle(
                color: esMio ? Colors.white70 : Colors.grey.shade500,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAreaEntrada() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _mensajeController,
                textCapitalization: TextCapitalization.sentences,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                decoration: InputDecoration(
                  hintText: 'Escribe un mensaje...',
                  hintStyle: TextStyle(color: Colors.grey.shade400),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  filled: true,
                  fillColor: const Color(0xFFF1F5F9),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: _isSending ? null : _enviarMensaje,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _primaryGreen,
                  shape: BoxShape.circle,
                ),
                child: _isSending
                    ? const Padding(
                        padding: EdgeInsets.all(14.0),
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded, color: Colors.white, size: 22),
              ),
            ),
          ],
        ),
      ),
    );
  }
}