import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/app_colors.dart';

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
      final query = _supabase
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
      backgroundColor: AppColors.bgColor,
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
                        fontFamily: 'Georgia',
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDark,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: _loadPedidos,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.borderColor,
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.refresh,
                        color: AppColors.primaryGreen,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Filtros por estado
            SizedBox(
              height: 42,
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
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.primaryGreen : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected ? AppColors.primaryGreen : AppColors.borderColor,
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          e['label'] as String,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isSelected ? Colors.white : AppColors.textGrey,
                          ),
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
                  ? const Center(
                      child: CircularProgressIndicator(color: AppColors.primaryGreen),
                    )
                  : _pedidosFiltrados.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.inbox_outlined,
                                size: 56,
                                color: AppColors.borderColor,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'No hay pedidos en este estado',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  color: AppColors.textGrey,
                                ),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          color: AppColors.primaryGreen,
                          onRefresh: _loadPedidos,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                            itemCount: _pedidosFiltrados.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 12),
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

// ── Tarjeta de Pedido ─────────────────────────────────────────────────────────

class _PedidoCard extends StatelessWidget {
  final Map<String, dynamic> pedido;

  const _PedidoCard({required this.pedido});

  static const Map<String, Map<String, dynamic>> _estadoConfig = {
    'pendiente': {
      'label': 'Pendiente',
      'color': AppColors.warning,
      'bg': Color(0xFFFEF3C7),
      'icon': Icons.hourglass_empty,
    },
    'en_proceso': {
      'label': 'En proceso',
      'color': AppColors.accentGreen,
      'bg': AppColors.lightGreen,
      'icon': Icons.autorenew,
    },
    'terminado': {
      'label': 'Terminado',
      'color': AppColors.primaryGreen,
      'bg': Color(0xFFDCFCE7),
      'icon': Icons.check_circle_outline,
    },
    'entregado': {
      'label': 'Entregado',
      'color': Color(0xFF1E40AF),
      'bg': Color(0xFFDBEAFE),
      'icon': Icons.local_shipping_outlined,
    },
  };

  @override
  Widget build(BuildContext context) {
    final estado = pedido['estado'] as String? ?? 'pendiente';
    final cfg = _estadoConfig[estado] ?? {
      'label': estado,
      'color': AppColors.textGrey,
      'bg': AppColors.mutedBg,
      'icon': Icons.info_outline,
    };
    final clientName =
        (pedido['profiles'] as Map<String, dynamic>?)?['full_name'] as String? ??
            'Cliente';
    final descripcion = pedido['descripcion'] as String? ?? 'Sin descripción';
    final fecha = pedido['created_at'] as String? ?? '';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.borderColor,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: cfg['bg'] as Color,
              shape: BoxShape.circle,
            ),
            child: Icon(
              cfg['icon'] as IconData,
              color: cfg['color'] as Color,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  clientName,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  descripcion,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textGrey,
                  ),
                ),
                if (fecha.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    fecha.substring(0, 10),
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textGrey,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: cfg['bg'] as Color,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              cfg['label'] as String,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: cfg['color'] as Color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
