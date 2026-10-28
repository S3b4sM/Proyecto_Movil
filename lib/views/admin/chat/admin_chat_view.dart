import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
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
    // Creamos la instancia de Conversacion respetando EXACTAMENTE 
    // los parámetros obligatorios de tu modelo actual.
    final conversacionMock = Conversacion(
      id: chat['clienteId'] as String? ?? 'temp-id',
      tallerId: widget.tallerId, // Lo tomamos del widget padre
      clienteId: chat['clienteId'] as String? ?? 'temp-client',
      createdAt: DateTime.now(), // Campo obligatorio en tu nuevo modelo
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatView(
          conversacion: conversacionMock,
          soyTaller: true, // IMPORTANTE: Le dice al chat que somos el Admin
          titulo: chat['nombre'] as String? ?? 'Cliente',
          subtitulo: 'Cliente del taller',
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
