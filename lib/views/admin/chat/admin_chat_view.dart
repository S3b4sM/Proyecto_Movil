import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminChatView extends StatefulWidget {
  final String tallerId;

  const AdminChatView({super.key, required this.tallerId});

  @override
  State<AdminChatView> createState() => _AdminChatViewState();
}

class _AdminChatViewState extends State<AdminChatView> {
  final _supabase = Supabase.instance.client;

  static const Color _primary = Color(0xFF1A4331);
  static const Color _bg = Color(0xFFF8FAFC);
  static const Color _textDark = Color(0xFF0F172A);
  static const Color _textGrey = Color(0xFF64748B);

  bool _isLoading = true;
  List<Map<String, dynamic>> _chats = [];

  @override
  void initState() {
    super.initState();
    _loadChats();
  }

  Future<void> _loadChats() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      // Intentar cargar clientes asociados a pedidos del taller
      final pedidos = await _supabase
          .from('pedidos')
          .select('cliente_id, profiles(id, full_name, phone)')
          .eq('taller_id', widget.tallerId);

      final Map<String, Map<String, dynamic>> uniqueClients = {};
      for (final p in (pedidos as List)) {
        final profile = p['profiles'] as Map<String, dynamic>?;
        if (profile != null && profile['id'] != null) {
          final id = profile['id'] as String;
          if (!uniqueClients.containsKey(id)) {
            uniqueClients[id] = {
              'clienteId': id,
              'nombre': profile['full_name'] ?? 'Cliente',
              'telefono': profile['phone'] ?? '',
              'ultimoMensaje': 'Hola, ¿cómo va el progreso de mi prenda?',
              'hora': 'Hoy',
              'noLeidos': 1,
            };
          }
        }
      }

      if (uniqueClients.isNotEmpty) {
        _chats = uniqueClients.values.toList();
      } else {
        // Conversaciones iniciales de muestra para el taller
        _chats = [
          {
            'clienteId': 'mock-1',
            'nombre': 'Carlos Mendoza',
            'telefono': '+57 300 123 4567',
            'ultimoMensaje': '¿Tienen disponibilidad para un ajuste de traje el viernes?',
            'hora': '10:30 AM',
            'noLeidos': 2,
          },
          {
            'clienteId': 'mock-2',
            'nombre': 'María Paula Gómez',
            'telefono': '+57 311 987 6543',
            'ultimoMensaje': 'Muchas gracias por la atención, el vestido quedó perfecto.',
            'hora': 'Ayer',
            'noLeidos': 0,
          },
          {
            'clienteId': 'mock-3',
            'nombre': 'Andrés Felipe Restrepo',
            'telefono': '+57 315 555 7890',
            'ultimoMensaje': '¿Aceptan pagos por transferencia bancaria?',
            'hora': 'Lunes',
            'noLeidos': 0,
          },
        ];
      }
    } catch (_) {
      _chats = [
        {
          'clienteId': 'mock-1',
          'nombre': 'Carlos Mendoza',
          'telefono': '+57 300 123 4567',
          'ultimoMensaje': '¿Tienen disponibilidad para un ajuste de traje el viernes?',
          'hora': '10:30 AM',
          'noLeidos': 2,
        },
        {
          'clienteId': 'mock-2',
          'nombre': 'María Paula Gómez',
          'telefono': '+57 311 987 6543',
          'ultimoMensaje': 'Muchas gracias por la atención, el vestido quedó perfecto.',
          'hora': 'Ayer',
          'noLeidos': 0,
        },
      ];
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _openChatRoom(Map<String, dynamic> chat) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _AdminChatRoomView(
          clienteNombre: chat['nombre'] as String? ?? 'Cliente',
          clienteId: chat['clienteId'] as String? ?? '',
          tallerId: widget.tallerId,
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

            // Lista de Chats
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: _primary))
                  : _chats.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.chat_bubble_outline,
                                  size: 64, color: Colors.grey.shade300),
                              const SizedBox(height: 12),
                              const Text(
                                'No hay mensajes recibidos aún',
                                style: TextStyle(fontSize: 15, color: _textGrey),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          color: _primary,
                          onRefresh: _loadChats,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                            itemCount: _chats.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final chat = _chats[index];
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

// ── Pantalla individual de conversación interactiva ──────────────────────────

class _AdminChatRoomView extends StatefulWidget {
  final String clienteNombre;
  final String clienteId;
  final String tallerId;

  const _AdminChatRoomView({
    required this.clienteNombre,
    required this.clienteId,
    required this.tallerId,
  });

  @override
  State<_AdminChatRoomView> createState() => _AdminChatRoomViewState();
}

class _AdminChatRoomViewState extends State<_AdminChatRoomView> {
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  static const Color _primary = Color(0xFF1A4331);

  final List<Map<String, dynamic>> _messages = [
    {
      'esAdmin': false,
      'texto': 'Hola, buen día. Quería consultar sobre el estado de mi confección.',
      'hora': '10:28 AM',
    },
    {
      'esAdmin': true,
      'texto': '¡Hola! Claro que sí, tu pedido se encuentra en proceso de prueba de forro.',
      'hora': '10:30 AM',
    },
  ];

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _enviarMensaje() {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _messages.add({
        'esAdmin': true,
        'texto': text,
        'hora': 'Ahora',
      });
      _msgCtrl.clear();
    });

    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: _primary.withValues(alpha: 0.1),
              child: Text(
                widget.clienteNombre.isNotEmpty ? widget.clienteNombre[0] : 'C',
                style: const TextStyle(
                  color: _primary,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.clienteNombre,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const Text(
                    'Cliente del Taller',
                    style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              itemCount: _messages.length,
              itemBuilder: (context, i) {
                final m = _messages[i];
                final esAdmin = m['esAdmin'] as bool;
                return Align(
                  alignment: esAdmin ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.75,
                    ),
                    decoration: BoxDecoration(
                      color: esAdmin ? _primary : Colors.white,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(16),
                        topRight: const Radius.circular(16),
                        bottomLeft: Radius.circular(esAdmin ? 16 : 4),
                        bottomRight: Radius.circular(esAdmin ? 4 : 16),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: esAdmin
                          ? CrossAxisAlignment.end
                          : CrossAxisAlignment.start,
                      children: [
                        Text(
                          m['texto'] as String,
                          style: TextStyle(
                            color: esAdmin ? Colors.white : const Color(0xFF0F172A),
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          m['hora'] as String,
                          style: TextStyle(
                            fontSize: 10,
                            color: esAdmin ? Colors.white70 : const Color(0xFF94A3B8),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Barra inferior de envío
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      decoration: InputDecoration(
                        hintText: 'Escribe una respuesta...',
                        hintStyle: const TextStyle(fontSize: 14, color: Color(0xFF94A3B8)),
                        filled: true,
                        fillColor: const Color(0xFFF1F5F9),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onSubmitted: (_) => _enviarMensaje(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _enviarMensaje,
                    style: IconButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.send, size: 20),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
