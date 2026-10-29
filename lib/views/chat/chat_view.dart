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

  bool _esMensajeMio(bool mensajeDeTaller) {
    return widget.soyTaller ? mensajeDeTaller : !mensajeDeTaller;
  }

  Future<void> _enviarMensaje() async {
    final texto = _mensajeController.text.trim();
    if (texto.isEmpty) return;

    final user = _supabase.auth.currentUser;
    if (user == null) return;

    setState(() => _isSending = true);
    _mensajeController.clear(); 

    try {
      await _supabase.from('mensajes').insert({
        'conversacion_id': widget.conversacion.id.toString(),
        'taller_id': widget.conversacion.tallerId.toString(),
        'autor_id': user.id.toString(),
        'de_taller': widget.soyTaller,
        'contenido': texto,
      });

      final int noLeidosClienteActual = int.tryParse(widget.conversacion.noLeidosCliente.toString()) ?? 0;
      final int noLeidosTallerActual = int.tryParse(widget.conversacion.noLeidosTaller.toString()) ?? 0;

      final Map<String, dynamic> updateData = {
        'ultimo_mensaje': texto,
        'ultimo_mensaje_at': DateTime.now().toIso8601String(),
      };

      if (widget.soyTaller) {
        updateData['no_leidos_cliente'] = noLeidosClienteActual + 1;
      } else {
        updateData['no_leidos_taller'] = noLeidosTallerActual + 1;
      }

      await _supabase.from('conversaciones').update(updateData).eq('id', widget.conversacion.id.toString());
      
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al enviar: $e'), backgroundColor: Colors.red),
        );
        _mensajeController.text = texto; 
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {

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
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: mensajes.length,
                  itemBuilder: (context, index) {
                    final msg = mensajes[index];
                    
                    final String contenido = msg['contenido']?.toString() ?? '';
                    final bool deTaller = msg['de_taller'] as bool? ?? false;
                    final String createdAtStr = msg['created_at']?.toString() ?? DateTime.now().toIso8601String();

                    // Evaluamos si el mensaje es propio según la vista activa (Cliente o Taller)
                    final esMio = _esMensajeMio(deTaller);
                    
                    DateTime fecha;
                    try {
                      fecha = DateTime.parse(createdAtStr).toLocal();
                    } catch (_) {
                      fecha = DateTime.now();
                    }
                    
                    final horaString = DateFormat('hh:mm a').format(fecha);

                    return _buildBurbujaMensaje(
                      contenido: contenido,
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