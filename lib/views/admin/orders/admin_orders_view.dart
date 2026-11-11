import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/app_colors.dart';
import '../../../core/app_error.dart';
import '../../../core/busqueda.dart';
import '../../../core/periodo_pedidos.dart';
import '../../../shared/widgets/filtros_lista.dart';
import '../../../core/formatos.dart';
import '../../../models/pedido.dart';
import '../../../models/usuario.dart';
import '../../tailor/orders/pedido_detalle_view.dart';
import '../../tailor/orders/nuevo_pedido_sheet.dart';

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
  String _busqueda = '';

  /// Por defecto solo los pedidos de los últimos 2 meses (y los activos).
  PeriodoPedidos _periodo = const PeriodoPedidos();
  String? _error;
  RealtimeChannel? _canal;
  Timer? _recarga;
  int _carga = 0;

  static const List<Map<String, dynamic>> _estados = [
    {'value': 'todos', 'label': 'Todos'},
    {'value': 'activos', 'label': 'Activos'},
    {'value': 'historial', 'label': 'Historial'},
    {'value': 'Pendiente', 'label': 'Pendiente'},
    {'value': 'En proceso', 'label': 'En proceso'},
    {'value': 'Terminado', 'label': 'Terminado'},
    {'value': 'Entregado', 'label': 'Entregado'},
  ];

  @override
  void initState() {
    super.initState();
    _loadPedidos();
    _canal = _supabase
        .channel('pedidos-admin-${widget.tallerId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'pedidos',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'taller_id',
            value: widget.tallerId,
          ),
          callback: (_) {
            _recarga?.cancel();
            _recarga = Timer(const Duration(milliseconds: 300), _loadPedidos);
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    _recarga?.cancel();
    if (_canal != null) unawaited(_supabase.removeChannel(_canal!));
    super.dispose();
  }

  Future<void> _nuevoPedido() async {
    final pedido = await mostrarNuevoPedido(context, widget.tallerId);
    if (pedido != null && mounted) await _loadPedidos();
  }

  Future<void> _abrirDetalle(Map<String, dynamic> datos) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PedidoDetalleView(
          pedido: Pedido.fromJson(datos),
          rol: AppRole.admin,
        ),
      ),
    );
    if (mounted) await _loadPedidos();
  }

  Future<void> _loadPedidos() async {
    if (!mounted) return;
    final carga = ++_carga;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final pedidos = <Map<String, dynamic>>[];
      for (var inicio = 0; ; inicio += 500) {
        final pagina = await _periodo
            .aplicar(_supabase
                .from('pedidos')
                .select('*, clientes(nombre_completo), catalogo_prendas(nombre)')
                .eq('taller_id', widget.tallerId))
            .order('created_at', ascending: false)
            .order('id')
            .range(inicio, inicio + 499);
        pedidos.addAll(pagina);
        if (pagina.length < 500) break;
      }
      if (mounted && carga == _carga) setState(() => _pedidos = pedidos);
    } catch (e) {
      if (mounted && carga == _carga) {
        setState(() => _error = mensajeDeError(e));
      }
    } finally {
      if (mounted && carga == _carga) setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> get _pedidosFiltrados {
    final entregado = EstadoPedido.entregado.valor;
    return _pedidos.where((p) {
      final estado = p['estado'];
      final pasaEstado = switch (_filtroEstado) {
        'todos' => true,
        'activos' => estado != entregado,
        'historial' => estado == entregado,
        _ => estado == _filtroEstado,
      };
      if (!pasaEstado) return false;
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
    _loadPedidos();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgColor,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _nuevoPedido,
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Nuevo pedido'),
      ),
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
                        fontFamily: 'Cormorant',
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

            // Búsqueda y periodo
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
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
                    onTap: () =>
                        setState(() => _filtroEstado = e['value'] as String),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primaryGreen
                            : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primaryGreen
                              : AppColors.borderColor,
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
                            color: isSelected
                                ? Colors.white
                                : AppColors.textGrey,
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
                      child: CircularProgressIndicator(
                        color: AppColors.primaryGreen,
                      ),
                    )
                  : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.cloud_off,
                              color: AppColors.textGrey,
                              size: 40,
                            ),
                            const SizedBox(height: 12),
                            Text(_error!, textAlign: TextAlign.center),
                            TextButton(
                              onPressed: _loadPedidos,
                              child: const Text('Reintentar'),
                            ),
                          ],
                        ),
                      ),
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
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Text(
                              _busqueda.trim().isNotEmpty
                                  ? 'Ningún pedido coincide con "${_busqueda.trim()}"'
                                  : 'No hay pedidos en este estado en "${_periodo.etiqueta()}"',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 14.5,
                                color: AppColors.textGrey,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      color: AppColors.primaryGreen,
                      onRefresh: _loadPedidos,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                        itemCount: _pedidosFiltrados.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, i) {
                          final p = _pedidosFiltrados[i];
                          return InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => _abrirDetalle(p),
                            child: _PedidoCard(pedido: p),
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

// ── Tarjeta de Pedido ─────────────────────────────────────────────────────────

class _PedidoCard extends StatelessWidget {
  final Map<String, dynamic> pedido;

  const _PedidoCard({required this.pedido});

  static const Map<String, Map<String, dynamic>> _estadoConfig = {
    'Pendiente': {
      'label': 'Pendiente',
      'color': AppColors.warning,
      'bg': Color(0xFFF5EBD6),
      'icon': Icons.hourglass_empty,
    },
    'En proceso': {
      'label': 'En proceso',
      'color': AppColors.accentGreen,
      'bg': AppColors.lightGreen,
      'icon': Icons.autorenew,
    },
    'Terminado': {
      'label': 'Terminado',
      'color': AppColors.primaryGreen,
      'bg': Color(0xFFE1ECDF),
      'icon': Icons.check_circle_outline,
    },
    'Entregado': {
      'label': 'Entregado',
      'color': Color(0xFF4A6378),
      'bg': Color(0xFFDBEAFE),
      'icon': Icons.local_shipping_outlined,
    },
  };

  @override
  Widget build(BuildContext context) {
    final estado = pedido['estado'] as String? ?? 'Pendiente';
    final cfg =
        _estadoConfig[estado] ??
        {
          'label': estado,
          'color': AppColors.textGrey,
          'bg': AppColors.mutedBg,
          'icon': Icons.info_outline,
        };
    final clientName =
        (pedido['clientes'] as Map<String, dynamic>?)?['nombre_completo']
            as String? ??
        'Cliente';
    final prenda =
        (pedido['catalogo_prendas'] as Map<String, dynamic>?)?['nombre']
            as String?;
    final descripcion =
        prenda ?? pedido['observaciones'] as String? ?? 'Pedido de confección';
    final fecha = DateTime.tryParse(pedido['created_at'] as String? ?? '');
    final precio = (pedido['precio_total'] as num?)?.toDouble() ?? 0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderColor, width: 1),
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
                Text(
                  moneda(precio),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryGreen,
                  ),
                ),
                if (fecha != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    fechaCorta(fecha.toLocal()),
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
