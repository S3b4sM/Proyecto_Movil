import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/busqueda.dart';
import '../../../shared/widgets/filtros_lista.dart';
import '../../chat/chat_view.dart';
import '../../../models/conversacion.dart';

class AdminChatView extends StatefulWidget {
  final String tallerId;

  const AdminChatView({super.key, required this.tallerId});

  @override
  State<AdminChatView> createState() => _AdminChatViewState();
}

class _AdminChatViewState extends State<AdminChatView> {
  final _supabase = Supabase.instance.client;

  static const Color _primary = Color(0xFF314C3B);
  static const Color _bg = Color(0xFFF7F3EA);
  static const Color _textDark = Color(0xFF1E2A22);
  static const Color _textGrey = Color(0xFF6E776C);

  bool _isLoading = true;
  List<Map<String, dynamic>> _chats = [];
  String _busqueda = '';

  /// Chats filtrados por nombre o teléfono del cliente.
  List<Map<String, dynamic>> get _visibles => [
        for (final c in _chats)
          if (coincideBusqueda(_busqueda, [c['nombre'] as String?, c['telefono'] as String?])) c,
      ];

  @override
  void initState() {
    super.initState();
    _loadChats();
  }

  Future<void> _loadChats() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final response = await _supabase
          .from('conversaciones')
          .select('''
            id,
            cliente_id,
            ultimo_mensaje,
            ultimo_mensaje_at,
            no_leidos_taller,
            clientes!inner(id, nombre_completo, telefono, email)
          ''')
          .eq('taller_id', widget.tallerId)
          .order('ultimo_mensaje_at', ascending: false);

      final List<Map<String, dynamic>> loadedChats = [];

      for (final item in (response as List)) {
        final cliente = item['clientes'] as Map<String, dynamic>?;
        final nombreCliente = cliente?['nombre_completo'] ?? 'Cliente';
        final telefonoCliente = cliente?['telefono'] ?? '';
        final ultimoMsg = item['ultimo_mensaje'] ?? 'Inicia una conversación';
        final noLeidos = item['no_leidos_taller'] as int? ?? 0;
        
        // Formato rápido de hora/fecha
        String horaFormateada = 'Hoy';
        if (item['ultimo_mensaje_at'] != null) {
          final fechaMsg = DateTime.parse(item['ultimo_mensaje_at']).toLocal();
          horaFormateada = '${fechaMsg.hour.toString().padLeft(2, '0')}:${fechaMsg.minute.toString().padLeft(2, '0')}';
        }

        loadedChats.add({
          'conversacionId': item['id'],
          'clienteId': item['cliente_id'],
          'nombre': nombreCliente,
          'telefono': telefonoCliente,
          'ultimoMensaje': ultimoMsg,
          'hora': horaFormateada,
          'noLeidos': noLeidos,
        });
      }

      if (mounted) {
        setState(() {
          _chats = loadedChats;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error cargando chats del admin: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _openChatRoom(Map<String, dynamic> chat) {
    final conversacionReal = Conversacion(
      id: chat['conversacionId'] as String,
      tallerId: widget.tallerId,
      clienteId: chat['clienteId'] as String,
      createdAt: DateTime.now(),
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatView(
          conversacion: conversacionReal,
          soyTaller: true, 
          titulo: chat['nombre'] as String? ?? 'Cliente',
          subtitulo: chat['telefono'] ?? 'Cliente del taller',
          iniciales: (chat['nombre'] as String? ?? 'C').substring(0, 1).toUpperCase(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cabecera
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bandeja de Mensajes',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: _textDark,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Atención directa a clientes del taller',
                        style: TextStyle(fontSize: 13, color: _textGrey),
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: _loadChats,
                    icon: const Icon(Icons.refresh, color: _primary),
                  ),
                ],
              ),
            ),

            if (_chats.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: CampoBusqueda(
                  hint: 'Buscar cliente',
                  onChanged: (texto) => setState(() => _busqueda = texto),
                ),
              ),

            // Lista de Chats
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: _primary))
                  : _visibles.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.chat_bubble_outline,
                                  size: 64, color: Colors.grey.shade300),
                              const SizedBox(height: 12),
                              Text(
                                _chats.isEmpty
                                    ? 'No hay mensajes recibidos aún'
                                    : 'Ningún chat coincide con "${_busqueda.trim()}"',
                                style: const TextStyle(fontSize: 15, color: _textGrey),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          color: _primary,
                          onRefresh: _loadChats,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                            itemCount: _visibles.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final chat = _visibles[index];
                              final noLeidos = (chat['noLeidos'] as int?) ?? 0;

                              return InkWell(
                                onTap: () => _openChatRoom(chat),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.05),
                                        blurRadius: 10,
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 24,
                                        backgroundColor:
                                            _primary.withValues(alpha: 0.1),
                                        child: Text(
                                          (chat['nombre'] as String? ?? 'C')[0]
                                              .toUpperCase(),
                                          style: const TextStyle(
                                            color: _primary,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 18,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              chat['nombre'] as String? ?? 'Cliente',
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: noLeidos > 0
                                                    ? FontWeight.bold
                                                    : FontWeight.w600,
                                                color: _textDark,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              chat['ultimoMensaje'] as String? ?? '',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: noLeidos > 0
                                                    ? _textDark
                                                    : _textGrey,
                                                fontWeight: noLeidos > 0
                                                    ? FontWeight.w500
                                                    : FontWeight.normal,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            chat['hora'] as String? ?? '',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: noLeidos > 0
                                                  ? _primary
                                                  : _textGrey,
                                              fontWeight: noLeidos > 0
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          if (noLeidos > 0)
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                  horizontal: 7, vertical: 2),
                                              decoration: const BoxDecoration(
                                                color: _primary,
                                                shape: BoxShape.circle,
                                              ),
                                              child: Text(
                                                '$noLeidos',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
