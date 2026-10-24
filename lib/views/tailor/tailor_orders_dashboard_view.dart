import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'widgets/create_order_bottom_sheet.dart';

class TailorOrdersDashboardView extends StatefulWidget {
  final String tallerId;

  const TailorOrdersDashboardView({
    super.key,
    required this.tallerId,
  });

  @override
  State<TailorOrdersDashboardView> createState() => _TailorOrdersDashboardViewState();
}

class _TailorOrdersDashboardViewState extends State<TailorOrdersDashboardView> {
  final SupabaseClient _supabase = Supabase.instance.client;
  
  String _selectedFilter = 'Todos';
  bool _isLoading = true;
  List<Map<String, dynamic>> _pedidos = [];

  // Métricas
  int _activosCount = 0;
  int _pendientesCount = 0;
  int _terminadosCount = 0;

  @override
  void initState() {
    super.initState();
    _fetchPedidos();
  }

  Future<void> _fetchPedidos() async {
    setState(() => _isLoading = true);
    try {
      final response = await _supabase
          .from('pedidos')
          .select('''
            id,
            estado,
            fecha_entrega,
            observaciones,
            created_at,
            profiles:cliente_id (nombre_completo, foto_url),
            catalogo_prendas:prenda_id (nombre, categoria)
          ''')
          .eq('taller_id', widget.tallerId)
          .order('created_at', ascending: false);

      final data = List<Map<String, dynamic>>.from(response);

      if (!mounted) return;
      setState(() {
        _pedidos = data;
        _activosCount = data.where((p) => p['estado'] != 'Entregado').length;
        _pendientesCount = data.where((p) => p['estado'] == 'Pendiente').length;
        _terminadosCount = data.where((p) => p['estado'] == 'Terminado').length;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cargar pedidos: $e')),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _actualizarEstadoPedido(String pedidoId, String nuevoEstado) async {
    try {
      await _supabase
          .from('pedidos')
          .update({'estado': nuevoEstado})
          .eq('id', pedidoId);

      _fetchPedidos(); // Recargar datos

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Pedido actualizado a "$nuevoEstado"'),
            backgroundColor: const Color(0xFF1A4331),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al actualizar estado: $e')),
        );
      }
    }
  }

  Color _getEstadoColor(String estado) {
    switch (estado) {
      case 'Pendiente':
        return const Color(0xFFF59E0B); // Ámbar
      case 'En proceso':
        return const Color(0xFF2563EB); // Azul
      case 'Terminado':
        return const Color(0xFF10B981); // Verde
      case 'Entregado':
        return const Color(0xFF64748B); // Gris
      default:
        return Colors.grey;
    }
  }

  List<Map<String, dynamic>> get _pedidosFiltrados {
    if (_selectedFilter == 'Todos') {
      return _pedidos;
    }
    return _pedidos.where((p) => p['estado'] == _selectedFilter).toList();
  }

  void _abrirModalCrearPedido() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => CreateOrderBottomSheet(
        tallerId: widget.tallerId,
        onOrderCreated: _fetchPedidos,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _abrirModalCrearPedido,
        backgroundColor: const Color(0xFF1A4331),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'Nuevo Pedido',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Panel del Sastre',
          style: TextStyle(
            color: Color(0xFF1A4331),
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFF1A4331)),
            onPressed: _fetchPedidos,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: Color(0xFF1A4331),
              ),
            )
          : RefreshIndicator(
              onRefresh: _fetchPedidos,
              color: const Color(0xFF1A4331),
              child: CustomScrollView(
                slivers: [
                  // 1. Tarjetas de Métricas Rápidas
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        children: [
                          _buildMetricCard(
                            title: 'Activos',
                            value: '$_activosCount',
                            icon: Icons.pending_actions,
                            color: const Color(0xFF2563EB),
                          ),
                          const SizedBox(width: 12),
                          _buildMetricCard(
                            title: 'Pendientes',
                            value: '$_pendientesCount',
                            icon: Icons.hourglass_empty,
                            color: const Color(0xFFF59E0B),
                          ),
                          const SizedBox(width: 12),
                          _buildMetricCard(
                            title: 'Terminados',
                            value: '$_terminadosCount',
                            icon: Icons.check_circle_outline,
                            color: const Color(0xFF10B981),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 2. Chips de Filtros de Estado
                  SliverToBoxAdapter(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Row(
                        children: [
                          'Todos',
                          'Pendiente',
                          'En proceso',
                          'Terminado',
                          'Entregado'
                        ].map((filter) {
                          final isSelected = _selectedFilter == filter;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: FilterChip(
                              label: Text(filter),
                              selected: isSelected,
                              onSelected: (selected) {
                                setState(() {
                                  _selectedFilter = filter;
                                });
                              },
                              selectedColor: const Color(0xFF1A4331),
                              backgroundColor: Colors.white,
                              labelStyle: TextStyle(
                                color: isSelected ? Colors.white : Colors.black87,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                                side: BorderSide(
                                  color: isSelected
                                      ? const Color(0xFF1A4331)
                                      : Colors.grey.shade300,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),

                  const SliverToBoxAdapter(child: SizedBox(height: 16)),

                  // 3. Lista de Tarjetas de Pedidos
                  _pedidosFiltrados.isEmpty
                      ? SliverFillRemaining(
                          child: Center(
                            child: Text(
                              'No hay pedidos en estado "$_selectedFilter"',
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                          ),
                        )
                      : SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 16.0),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                final pedido = _pedidosFiltrados[index];
                                return _buildOrderCard(pedido);
                              },
                              childCount: _pedidosFiltrados.length,
                            ),
                          ),
                        ),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1A4331),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> pedido) {
    final cliente = pedido['profiles'] as Map<String, dynamic>?;
    final prenda = pedido['catalogo_prendas'] as Map<String, dynamic>?;
    final estado = pedido['estado'] as String? ?? 'Pendiente';

    final nombreCliente = cliente?['nombre_completo'] ?? 'Cliente sin nombre';
    final nombrePrenda = prenda?['nombre'] ?? 'Servicio / Prenda';
    final estadoColor = _getEstadoColor(estado);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cabecera: Nombre de Cliente y Badge de Estado
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    nombreCliente,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Color(0xFF1A4331),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: estadoColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    estado,
                    style: TextStyle(
                      color: estadoColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Prenda / Servicio
            Row(
              children: [
                const Icon(Icons.checkroom, size: 16, color: Colors.grey),
                const SizedBox(width: 6),
                Text(
                  nombrePrenda,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.black87,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),

            if (pedido['observaciones'] != null &&
                (pedido['observaciones'] as String).isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Nota: ${pedido['observaciones']}',
                style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: Colors.grey.shade600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],

            const Divider(height: 24),

            // Pie de tarjeta: Selector rápido de cambio de estado
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Cambiar estado:',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                DropdownButtonHideUnderline(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: DropdownButton<String>(
                      value: estado,
                      isDense: true,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1A4331),
                      ),
                      items: <String>['Pendiente', 'En proceso', 'Terminado', 'Entregado']
                          .map((String value) {
                        return DropdownMenuItem<String>(
                          value: value,
                          child: Text(value),
                        );
                      }).toList(),
                      onChanged: (String? nuevoEstado) {
                        if (nuevoEstado != null && nuevoEstado != estado) {
                          _actualizarEstadoPedido(pedido['id'], nuevoEstado);
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
