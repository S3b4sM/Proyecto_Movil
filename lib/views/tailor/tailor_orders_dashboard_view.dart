import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/app_colors.dart';
import '../../core/app_error.dart';
import '../../core/busqueda.dart';
import '../../core/periodo_pedidos.dart';
import '../../shared/widgets/filtros_lista.dart';
import '../../models/pedido.dart';
import '../../models/usuario.dart';
import '../../services/pedido_service.dart';
import 'orders/pedido_detalle_view.dart';
import 'orders/nuevo_pedido_sheet.dart';

class TailorOrdersDashboardView extends StatefulWidget {
  final String tallerId;
  final AppRole rol;

  const TailorOrdersDashboardView({
    super.key,
    required this.tallerId,
    this.rol = AppRole.tailor,
  });

  @override
  State<TailorOrdersDashboardView> createState() => _TailorOrdersDashboardViewState();
}

class _TailorOrdersDashboardViewState extends State<TailorOrdersDashboardView> {
  final SupabaseClient _supabase = Supabase.instance.client;
  
  String _selectedFilter = 'Todos';
  bool _isLoading = true;
  List<Map<String, dynamic>> _pedidos = [];

  /// Por defecto solo los pedidos de los últimos 2 meses (y los activos).
  PeriodoPedidos _periodo = const PeriodoPedidos();
  String _busqueda = '';

  /// Ids de los pedidos asignados a quien mira, y si solo se ven esos.
  Set<String>? _mios;
  bool _soloMios = false;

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
      final response = await _periodo
          .aplicar(_supabase
              .from('pedidos')
              .select('''
            id,
            estado,
            fecha_entrega,
            observaciones,
            created_at,
            clientes (nombre_completo),
            catalogo_prendas (nombre, tipo)
          ''')
              .eq('taller_id', widget.tallerId))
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
      _cargarMios();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cargar pedidos: $e')),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  /// Pedidos asignados al usuario actual ("Mis trabajos"). Sin la
  /// migración de recepción no aparece el filtro.
  Future<void> _cargarMios() async {
    final yo = _supabase.auth.currentUser?.id;
    if (yo == null) return;
    try {
      final filas = await _supabase
          .from('pedidos')
          .select('id')
          .eq('taller_id', widget.tallerId)
          .eq('sastre_id', yo);
      if (mounted) setState(() => _mios = {for (final f in filas) f['id'] as String});
    } catch (_) {
      if (mounted) setState(() => _mios = null);
    }
  }

  /// Abre el detalle del pedido para editar fecha, precio, notas y estado
  Future<void> _abrirDetalle(String pedidoId) async {
    try {
      final pedido = await PedidoService().obtenerPedido(pedidoId);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PedidoDetalleView(pedido: pedido, rol: widget.rol),
        ),
      );
      _fetchPedidos();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo abrir el pedido: ${mensajeDeError(e)}')),
      );
    }
  }

  Color _getEstadoColor(String estado) {
    switch (estado) {
      case 'Pendiente':
        return const Color(0xFFC08A2E); // Ámbar
      case 'En proceso':
        return const Color(0xFF4A6378); // Azul
      case 'Terminado':
        return const Color(0xFF3F7A50); // Verde
      case 'Entregado':
        return const Color(0xFF6E776C); // Gris
      default:
        return Colors.grey;
    }
  }

  /// Por estado y por búsqueda (cliente o lo que encargaron).
  List<Map<String, dynamic>> get _pedidosFiltrados {
    return _pedidos.where((p) {
      if (_selectedFilter != 'Todos' && p['estado'] != _selectedFilter) return false;
      if (_soloMios && !(_mios?.contains(p['id']) ?? false)) return false;
      final cliente = p['clientes'] as Map<String, dynamic>?;
      final prenda = p['catalogo_prendas'] as Map<String, dynamic>?;
      return coincideBusqueda(_busqueda, [
        cliente?['nombre_completo'] as String?,
        prenda?['nombre'] as String?,
        p['observaciones'] as String?,
      ]);
    }).toList();
  }

  void _cambiarPeriodo(PeriodoPedidos periodo) {
    setState(() => _periodo = periodo);
    _fetchPedidos();
  }

  Future<void> _abrirModalCrearPedido() async {
    final creado = await mostrarNuevoPedido(context, widget.tallerId);
    if (creado != null) _fetchPedidos();
  }

  /// El sastre borra los pedidos pendientes o en proceso; admin y
  /// recepción, cualquiera (igual que las políticas RLS).
  bool _puedeEliminar(String estado) =>
      widget.rol == AppRole.admin ||
      widget.rol == AppRole.receptionist ||
      estado == EstadoPedido.pendiente.valor ||
      estado == EstadoPedido.enProceso.valor;

  Future<void> _eliminarPedido(Map<String, dynamic> pedido) async {
    final estado = pedido['estado'] as String? ?? 'Pendiente';
    final messenger = ScaffoldMessenger.of(context);
    if (!_puedeEliminar(estado)) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Un pedido terminado o entregado no se puede eliminar.'),
      ));
      return;
    }
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar pedido'),
        content: const Text('Se borrarán también sus pagos. Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB3261E)),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    try {
      await PedidoService().eliminarPedido(pedido['id'] as String);
      if (!mounted) return;
      setState(() => _pedidos.removeWhere((p) => p['id'] == pedido['id']));
      messenger.showSnackBar(const SnackBar(
        content: Text('Pedido eliminado'),
        backgroundColor: Color(0xFF314C3B),
      ));
      _fetchPedidos();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(mensajeDeError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EA),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _abrirModalCrearPedido,
        backgroundColor: const Color(0xFF314C3B),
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
            color: Color(0xFF314C3B),
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: Color(0xFF314C3B),
              ),
            )
          : RefreshIndicator(
              onRefresh: _fetchPedidos,
              color: const Color(0xFF314C3B),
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
                            color: const Color(0xFF4A6378),
                          ),
                          const SizedBox(width: 12),
                          _buildMetricCard(
                            title: 'Pendientes',
                            value: '$_pendientesCount',
                            icon: Icons.hourglass_empty,
                            color: const Color(0xFFC08A2E),
                          ),
                          const SizedBox(width: 12),
                          _buildMetricCard(
                            title: 'Terminados',
                            value: '$_terminadosCount',
                            icon: Icons.check_circle_outline,
                            color: const Color(0xFF3F7A50),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Búsqueda y periodo
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: CampoBusqueda(
                              hint: 'Buscar cliente o encargo',
                              onChanged: (texto) => setState(() => _busqueda = texto),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SelectorPeriodo(periodo: _periodo, onCambio: _cambiarPeriodo),
                        ],
                      ),
                    ),
                  ),

                  // Mis trabajos: lo que recepción o el admin me asignaron
                  if (_mios != null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FilterChip(
                            avatar: Icon(Icons.content_cut_rounded, size: 16,
                                color: _soloMios ? AppColors.marfil : AppColors.musgo),
                            label: Text('Mis trabajos · ${_mios!.length}'),
                            selected: _soloMios,
                            showCheckmark: false,
                            selectedColor: AppColors.musgo,
                            labelStyle: TextStyle(color: _soloMios ? AppColors.marfil : AppColors.textDark),
                            onSelected: (v) => setState(() => _soloMios = v),
                          ),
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
                              selectedColor: const Color(0xFF314C3B),
                              backgroundColor: Colors.white,
                              labelStyle: TextStyle(
                                color: isSelected ? Colors.white : Colors.black87,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                                side: BorderSide(
                                  color: isSelected
                                      ? const Color(0xFF314C3B)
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
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 24),
                              child: Text(
                                _busqueda.trim().isNotEmpty
                                    ? 'Ningún pedido coincide con "${_busqueda.trim()}"'
                                    : _selectedFilter == 'Todos'
                                        ? 'No hay pedidos en "${_periodo.etiqueta()}"'
                                        : 'No hay pedidos en estado "$_selectedFilter" '
                                            'en "${_periodo.etiqueta()}"',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.grey.shade600),
                              ),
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
                color: Color(0xFF314C3B),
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
    final cliente = pedido['clientes'] as Map<String, dynamic>?;
    final prenda = pedido['catalogo_prendas'] as Map<String, dynamic>?;
    final estado = pedido['estado'] as String? ?? 'Pendiente';

    final nombreCliente = cliente?['nombre_completo'] ?? 'Cliente sin nombre';
    final observaciones = (pedido['observaciones'] as String?)?.trim() ?? '';
    final encargo = Pedido.tituloEncargo(prenda?['nombre'] as String?, observaciones);
    // La nota completa solo si dice más que el título
    final nota = observaciones.toLowerCase() == encargo.toLowerCase() ? '' : observaciones;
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
      // Toda la tarjeta abre el detalle del pedido
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _abrirDetalle(pedido['id'] as String),
          onLongPress: () => _eliminarPedido(pedido),
          child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cabecera: lo que mandaron a hacer y el estado
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F3EA),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFD4A373).withValues(alpha: 0.6)),
                  ),
                  child: const Icon(Icons.content_cut, size: 20, color: Color(0xFF4C6B55)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ENCARGO',
                        style: TextStyle(
                          fontSize: 10.5,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF4C6B55),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        encargo,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                          height: 1.25,
                          color: Color(0xFF314C3B),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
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
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right, color: Colors.grey, size: 20),
              ],
            ),
            const SizedBox(height: 10),

            // Cliente
            Row(
              children: [
                const Icon(Icons.person_outline, size: 16, color: Colors.grey),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    nombreCliente,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.black87,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),

            if (nota.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Nota: $nota',
                style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: Colors.grey.shade600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            // El estado se cambia desde el detalle del pedido (tocando la tarjeta)
          ],
        ),
          ),
        ),
      ),
    );
  }
}