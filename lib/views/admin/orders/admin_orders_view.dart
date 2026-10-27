import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminOrdersView extends StatefulWidget {
  final String tallerId;

  const AdminOrdersView({super.key, required this.tallerId});

  @override
  State<AdminOrdersView> createState() => _AdminOrdersViewState();
}

class _AdminOrdersViewState extends State<AdminOrdersView> {
  final _supabase = Supabase.instance.client;

  List<Map<String, dynamic>> _pedidos = [];
  bool _isLoading = true;
  String _filtroEstado = 'todos';

  static const Color _primary = Color(0xFF1A4331);
  static const Color _bg = Color(0xFFF8FAFC);

  static const List<Map<String, dynamic>> _estados = [
    {'value': 'todos', 'label': 'Todos'},
    {'value': 'pendiente', 'label': 'Pendiente'},
    {'value': 'en_proceso', 'label': 'En proceso'},
    {'value': 'terminado', 'label': 'Terminado'},
    {'value': 'entregado', 'label': 'Entregado'},
  ];

  @override
  void initState() {
    super.initState();
    _loadPedidos();
  }

  Future<void> _loadPedidos() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      var query = _supabase
          .from('pedidos')
          .select('id, descripcion, estado, created_at, profiles(full_name)')
          .eq('taller_id', widget.tallerId)
          .order('created_at', ascending: false);

      final data = await query;
      if (mounted) {
        setState(() {
          _pedidos = List<Map<String, dynamic>>.from(data as List);
        });
      }
    } catch (_) {
      if (mounted) setState(() => _pedidos = []);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> get _pedidosFiltrados {
    if (_filtroEstado == 'todos') return _pedidos;
    return _pedidos.where((p) => p['estado'] == _filtroEstado).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Encabezado
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Gestión de Pedidos',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _loadPedidos,
                    icon: const Icon(Icons.refresh, color: _primary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Filtros por estado
            SizedBox(
              height: 40,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: _estados.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final e = _estados[i];
                  final isSelected = _filtroEstado == e['value'];
                  return GestureDetector(
                    onTap: () => setState(() => _filtroEstado = e['value'] as String),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected ? _primary : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected ? _primary : Colors.grey.shade300,
                        ),
                      ),
                      child: Text(
                        e['label'] as String,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: isSelected ? Colors.white : const Color(0xFF64748B),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),

            // Lista de pedidos
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: _primary))
                  : _pedidosFiltrados.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.inbox_outlined,
                                  size: 64, color: Colors.grey.shade300),
                              const SizedBox(height: 12),
                              Text(
                                'No hay pedidos',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          color: _primary,
                          onRefresh: _loadPedidos,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                            itemCount: _pedidosFiltrados.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (context, i) {
                              final p = _pedidosFiltrados[i];
                              return _PedidoCard(pedido: p);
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

// ── Estado visual ─────────────────────────────────────────────────────────────

class _PedidoCard extends StatelessWidget {
  final Map<String, dynamic> pedido;

  const _PedidoCard({required this.pedido});

  static const Map<String, Map<String, dynamic>> _estadoConfig = {
    'pendiente': {
      'label': 'Pendiente',
      'color': Color(0xFFB45309),
      'bg': Color(0xFFFEF9C3),
      'icon': Icons.hourglass_empty,
    },
    'en_proceso': {
      'label': 'En proceso',
      'color': Color(0xFF0369A1),
      'bg': Color(0xFFE0F2FE),
      'icon': Icons.autorenew,
    },
    'terminado': {
      'label': 'Terminado',
      'color': Color(0xFF166534),
      'bg': Color(0xFFDCFCE7),
      'icon': Icons.check_circle_outline,
    },
    'entregado': {
      'label': 'Entregado',
      'color': Color(0xFF6B7280),
      'bg': Color(0xFFF3F4F6),
      'icon': Icons.local_shipping_outlined,
    },
  };

  @override
  Widget build(BuildContext context) {
    final estado = pedido['estado'] as String? ?? 'pendiente';
    final cfg = _estadoConfig[estado] ??
        {'label': estado, 'color': Colors.grey, 'bg': Colors.grey.shade100, 'icon': Icons.info_outline};
    final clientName =
        (pedido['profiles'] as Map<String, dynamic>?)?['full_name'] as String? ?? 'Cliente';
    final descripcion = pedido['descripcion'] as String? ?? 'Sin descripción';
    final fecha = pedido['created_at'] as String? ?? '';

    return Container(
      padding: const EdgeInsets.all(16),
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
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cfg['bg'] as Color,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(cfg['icon'] as IconData, color: cfg['color'] as Color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  clientName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  descripcion,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF64748B),
                  ),
                ),
                if (fecha.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    fecha.substring(0, 10),
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade400),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: cfg['bg'] as Color,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              cfg['label'] as String,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: cfg['color'] as Color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
