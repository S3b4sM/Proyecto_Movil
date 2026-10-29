import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../widgets/order_detail_sheet.dart';

class ClientOrdersView extends StatefulWidget {
  final Function(int) onNavigate;

  const ClientOrdersView({
    super.key,
    required this.onNavigate,
  });

  @override
  State<ClientOrdersView> createState() => _ClientOrdersViewState();
}

class _ClientOrdersViewState extends State<ClientOrdersView> with SingleTickerProviderStateMixin {
  final _supabase = Supabase.instance.client;
  late TabController _tabController;
  
  bool _isLoading = true;
  List<Map<String, dynamic>> _pedidosActivos = [];
  List<Map<String, dynamic>> _pedidosHistorial = [];
  
  final Color _primaryGreen = const Color(0xFF1A4331);

  /// Escucha los cambios de la tabla pedidos (Realtime respeta RLS: solo
  /// llegan los pedidos del cliente) para recargar sin cerrar la app.
  RealtimeChannel? _canalPedidos;
  Timer? _recargaPendiente;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fetchPedidos();
    _escucharCambios();
  }

  @override
  void dispose() {
    _recargaPendiente?.cancel();
    final canal = _canalPedidos;
    if (canal != null) _supabase.removeChannel(canal);
    _tabController.dispose();
    super.dispose();
  }

  void _escucharCambios() {
    _canalPedidos = _supabase
        .channel('pedidos-cliente')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'pedidos',
          callback: (_) {
            // Varios cambios seguidos (ej. estado y precio) recargan una sola vez
            _recargaPendiente?.cancel();
            _recargaPendiente = Timer(
              const Duration(milliseconds: 400),
              () => _fetchPedidos(mostrarCarga: false),
            );
          },
        )
        .subscribe();
  }

  Future<void> _fetchPedidos({bool mostrarCarga = true}) async {
    if (!mounted) return;
    if (mostrarCarga) setState(() => _isLoading = true);

    final user = _supabase.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final response = await _supabase
          .from('pedidos')
          .select('''
            id,
            estado,
            fecha_entrega,
            precio_total,
            observaciones,
            created_at,
            clientes!inner(perfil_id),
            catalogo_prendas (nombre, tipo),
            talleres (name)
          ''')
          .eq('clientes.perfil_id', user.id)
          .order('created_at', ascending: false);

      final List<Map<String, dynamic>> activos = [];
      final List<Map<String, dynamic>> historial = [];

      for (var item in response) {
        final estado = item['estado'] ?? 'Pendiente';
        final esHistorial = estado == 'Entregado' || estado == 'Cancelado';
        
        final prenda = item['catalogo_prendas'];
        final taller = item['talleres'];
        
        String prendaNombre = 'Pedido Personalizado';
        if (prenda != null && prenda['nombre'] != null) {
          prendaNombre = prenda['nombre'];
        } else if (item['observaciones'] != null && item['observaciones'].toString().trim().isNotEmpty) {
          prendaNombre = item['observaciones'].toString().split('\n')[0];
          if (prendaNombre.length > 25) {
            prendaNombre = '${prendaNombre.substring(0, 25)}...';
          }
        }

        // Manejo seguro del costo para evitar fallos si es int o double
        final costoBruto = item['precio_total'];
        final bool tieneCosto = costoBruto != null && (costoBruto as num) > 0;

        final pedidoMap = {
          'id': 'PED-${item['id'].toString().substring(0, 6).toUpperCase()}',
          'estado': estado,
          'fechaEntrega': item['fecha_entrega'] != null 
              ? DateTime.parse(item['fecha_entrega']) 
              : DateTime.now(),
          'prenda': prendaNombre,
          'tipo': prenda != null ? (prenda['tipo'] ?? 'Servicio') : 'A medida',
          'taller': taller != null ? (taller['name'] ?? 'Sastrería') : 'Sastrería',
          'costo': tieneCosto ? '\$$costoBruto' : 'A convenir',
        };

        if (esHistorial) {
          historial.add(pedidoMap);
        } else {
          activos.add(pedidoMap);
        }
      }

      if (mounted) {
        setState(() {
          _pedidosActivos = activos;
          _pedidosHistorial = historial;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching orders: $e");
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cargar pedidos: $e')),
        );
      }
    }
  }

  void _abrirDetalle(Map<String, dynamic> pedido) {
    showOrderDetailSheet(
      context,
      pedido,
      onChat: () {
         widget.onNavigate(3); 
      },
      onVerPedidos: () {}
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Mis Pedidos',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 20,
            fontWeight: FontWeight.bold,
            fontFamily: 'Georgia',
          ),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: _primaryGreen,
          unselectedLabelColor: const Color(0xFF64748B),
          indicatorColor: _primaryGreen,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold),
          tabs: const [
            Tab(text: 'Activos'),
            Tab(text: 'Historial'),
          ],
        ),
      ),
      //TabBarView siempre está presente
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildList(_pedidosActivos, true),
          _buildList(_pedidosHistorial, false),
        ],
      ),
    );
  }

  Widget _buildList(List<Map<String, dynamic>> pedidos, bool isActivos) {
    // La validación de carga se hace dentro de cada pestaña
    if (_isLoading) {
      return Center(child: CircularProgressIndicator(color: _primaryGreen));
    }

    if (pedidos.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.receipt_long_outlined, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(
              isActivos ? 'No tienes pedidos activos' : 'No hay pedidos en el historial',
              style: TextStyle(fontSize: 16, color: Colors.grey.shade500, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: _primaryGreen,
      onRefresh: () => _fetchPedidos(mostrarCarga: false),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: pedidos.length,
        itemBuilder: (context, index) {
          final pedido = pedidos[index];
          return _buildOrderCard(pedido);
        },
      ),
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> pedido) {
    return GestureDetector(
      onTap: () => _abrirDetalle(pedido),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04), 
              blurRadius: 10, 
              offset: const Offset(0, 4)
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    pedido['taller'],
                    style: const TextStyle(fontSize: 13, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                EstadoChip(pedido['estado']),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              pedido['prenda'],
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.event_outlined, size: 16, color: Color(0xFF64748B)),
                const SizedBox(width: 6),
                Text(
                  OrderUtils.formatearFecha(pedido['fechaEntrega']),
                  style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                ),
                const Spacer(),
                Text(
                  pedido['costo'],
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }
}