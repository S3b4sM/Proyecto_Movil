import 'package:flutter/material.dart';
import '../../../core/app_colors.dart';
import '../widgets/order_detail_sheet.dart';

/// Vista de Pedidos del Cliente: Pestañas para pedidos activos e historial.
class ClientOrdersView extends StatefulWidget {
  /// Callback para cambiar de pestaña en [ClientMainView]
  /// (0 Inicio, 1 Mapa, 2 Pedidos, 3 Chat, 4 Perfil).
  final ValueChanged<int>? onNavigate;

  const ClientOrdersView({super.key, this.onNavigate});

  @override
  State<ClientOrdersView> createState() => _ClientOrdersViewState();
}

class _ClientOrdersViewState extends State<ClientOrdersView> {
  static const int _tabMapa = 1;
  static const int _tabChat = 3;

  // Mock data: Pedidos activos
  final List<Map<String, dynamic>> _pedidosActivos = [
    {
      'id': 'PED-1024',
      'prenda': 'Traje Azul Marino',
      'tipo': 'Alta Sastrería (2 piezas)',
      'taller': 'Sastrería La Elegancia',
      'fechaEntrega': DateTime(2026, 10, 28),
      'costo': '\$ 420.000',
      'estado': 'En Confección',
      'icono': Icons.checkroom_outlined,
    },
    {
      'id': 'PED-1029',
      'prenda': 'Camisa de Lino Blanco',
      'tipo': 'Camisería a Medida',
      'taller': 'El Taller de Don Manuel',
      'fechaEntrega': DateTime(2026, 11, 2),
      'costo': '\$ 130.000',
      'estado': 'En Proceso',
      'icono': Icons.dry_cleaning_outlined,
    },
    {
      'id': 'PED-1033',
      'prenda': 'Ajuste de Vestido de Gala',
      'tipo': 'Entalle y Bastas',
      'taller': 'Sastrería & Modas Camila',
      'fechaEntrega': DateTime(2026, 11, 5),
      'costo': '\$ 65.000',
      'estado': 'Pendiente',
      'icono': Icons.straighten_outlined,
    },
  ];

  // Mock data: Historial de pedidos completados
  final List<Map<String, dynamic>> _pedidosHistorial = [
    {
      'id': 'PED-0980',
      'prenda': 'Pantalón de Paño Gris',
      'tipo': 'Corte Clásico',
      'taller': 'El Taller de Don Manuel',
      'fechaEntrega': DateTime(2026, 9, 15),
      'costo': '\$ 150.000',
      'estado': 'Entregado',
      'icono': Icons.checkroom_outlined,
      'calificacion': 5,
    },
    {
      'id': 'PED-0912',
      'prenda': 'Saco Deportivo Marrón',
      'tipo': 'Saco Casual a Medida',
      'taller': 'Sastrería La Elegancia',
      'fechaEntrega': DateTime(2026, 8, 4),
      'costo': '\$ 310.000',
      'estado': 'Entregado',
      'icono': Icons.dry_cleaning_outlined,
      'calificacion': null,
    },
    {
      'id': 'PED-0854',
      'prenda': 'Ajuste de Cintura Pantalones (x2)',
      'tipo': 'Arreglo Rápido',
      'taller': 'Arreglos El Diamante',
      'fechaEntrega': DateTime(2026, 6, 12),
      'costo': '\$ 40.000',
      'estado': 'Entregado',
      'icono': Icons.straighten_outlined,
      'calificacion': 4,
    },
  ];

  void _navegar(int tab) => widget.onNavigate?.call(tab);

  Future<void> _refrescar() async {
    // Punto de integración para recargar pedidos desde Supabase
    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    setState(() {});
  }

  void _abrirDetalle(Map<String, dynamic> pedido) {
    showOrderDetailSheet(context, pedido, onChat: () => _navegar(_tabChat));
  }

  @override
  Widget build(BuildContext context) {
    final activos = List<Map<String, dynamic>>.from(_pedidosActivos)
      ..sort((a, b) =>
          (a['fechaEntrega'] as DateTime).compareTo(b['fechaEntrega'] as DateTime));
    final historial = List<Map<String, dynamic>>.from(_pedidosHistorial)
      ..sort((a, b) =>
          (b['fechaEntrega'] as DateTime).compareTo(a['fechaEntrega'] as DateTime));

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.bgColor,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ==========================================
              // ENCABEZADO Y SELECTOR DE PESTAÑAS
              // ==========================================
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Mis pedidos',
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${activos.length} en curso · ${historial.length} entregados',
                      style: const TextStyle(fontSize: 13, color: AppColors.textGrey),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      height: 46,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.borderColor),
                      ),
                      child: TabBar(
                        indicator: BoxDecoration(
                          color: AppColors.primaryGreen,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        indicatorSize: TabBarIndicatorSize.tab,
                        dividerColor: Colors.transparent,
                        labelColor: Colors.white,
                        unselectedLabelColor: AppColors.textGrey,
                        labelStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                        unselectedLabelStyle:
                            const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                        splashBorderRadius: BorderRadius.circular(10),
                        tabs: [
                          Tab(text: 'Activos (${activos.length})'),
                          Tab(text: 'Historial (${historial.length})'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              Expanded(
                child: TabBarView(
                  children: [
                    _buildLista(
                      activos,
                      itemBuilder: _buildActivoCard,
                      vacioTitulo: 'No tienes pedidos en curso',
                      vacioDetalle: 'Encuentra un sastre y crea tu primera prenda a medida.',
                    ),
                    _buildLista(
                      historial,
                      itemBuilder: _buildHistorialCard,
                      vacioTitulo: 'Aún no tienes pedidos entregados',
                      vacioDetalle: 'Aquí verás tus prendas una vez te sean entregadas.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Construye la lista de pedidos de cada pestaña (con estado vacío)
  Widget _buildLista(
    List<Map<String, dynamic>> pedidos, {
    required Widget Function(Map<String, dynamic>) itemBuilder,
    required String vacioTitulo,
    required String vacioDetalle,
  }) {
    if (pedidos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: const BoxDecoration(
                  color: AppColors.lightGreen,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.receipt_long_outlined,
                  size: 36,
                  color: AppColors.primaryGreen,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                vacioTitulo,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                vacioDetalle,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => _navegar(_tabMapa),
                style: FilledButton.styleFrom(backgroundColor: AppColors.primaryGreen),
                child: const Text('Buscar taller'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primaryGreen,
      onRefresh: _refrescar,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        itemCount: pedidos.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) => itemBuilder(pedidos[index]),
      ),
    );
  }

  /// Contenedor común de las tarjetas (blanco, borde suave, toque con ripple)
  Widget _tarjeta({required VoidCallback onTap, required Widget child}) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borderColor),
          ),
          child: child,
        ),
      ),
    );
  }

  /// Ícono de la prenda sobre un fondo del color de su estado
  Widget _iconoPrenda(Map<String, dynamic> pedido, {Color? fondo, Color? color}) {
    final estado = pedido['estado'] as String;
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: fondo ?? AppColors.estadoFondo(estado),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(
        pedido['icono'] as IconData,
        color: color ?? AppColors.estado(estado),
        size: 24,
      ),
    );
  }

  Widget _tituloPedido(Map<String, dynamic> pedido) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          pedido['prenda'] as String,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          pedido['taller'] as String,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
        ),
      ],
    );
  }

  // ==========================================
  // TARJETA: PEDIDO ACTIVO
  // ==========================================
  Widget _buildActivoCard(Map<String, dynamic> pedido) {
    final estado = pedido['estado'] as String;
    final fecha = pedido['fechaEntrega'] as DateTime;
    final cercano = OrderUtils.diasRestantes(fecha) <= 2;

    return _tarjeta(
      onTap: () => _abrirDetalle(pedido),
      child: Column(
        children: [
          Row(
            children: [
              _iconoPrenda(pedido),
              const SizedBox(width: 12),
              Expanded(child: _tituloPedido(pedido)),
              const SizedBox(width: 8),
              EstadoChip(estado),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: OrderUtils.progreso(estado),
              minHeight: 5,
              backgroundColor: AppColors.mutedBg,
              valueColor: AlwaysStoppedAnimation(AppColors.estado(estado)),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.event_outlined, size: 14, color: AppColors.textGrey),
              const SizedBox(width: 5),
              Text(
                OrderUtils.formatearFecha(fecha),
                style: const TextStyle(fontSize: 11.5, color: AppColors.textGrey),
              ),
              const SizedBox(width: 6),
              Text(
                '· ${OrderUtils.textoDias(fecha)}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: cercano ? AppColors.warning : AppColors.textGrey,
                ),
              ),
              const Spacer(),
              Text(
                pedido['costo'] as String,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryGreen,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // TARJETA: PEDIDO DEL HISTORIAL
  // ==========================================
  Widget _buildHistorialCard(Map<String, dynamic> pedido) {
    final fecha = pedido['fechaEntrega'] as DateTime;
    final calificacion = pedido['calificacion'] as int?;

    return _tarjeta(
      onTap: () => _abrirDetalle(pedido),
      child: Column(
        children: [
          Row(
            children: [
              _iconoPrenda(
                pedido,
                fondo: AppColors.mutedBg,
                color: AppColors.textGrey,
              ),
              const SizedBox(width: 12),
              Expanded(child: _tituloPedido(pedido)),
              const SizedBox(width: 8),
              Text(
                pedido['costo'] as String,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.borderColor),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.task_alt, size: 15, color: AppColors.accentGreen),
              const SizedBox(width: 5),
              Text(
                'Entregado el ${OrderUtils.formatearFecha(fecha)}',
                style: const TextStyle(fontSize: 11.5, color: AppColors.textGrey),
              ),
              const Spacer(),
              if (calificacion != null)
                _estrellas(calificacion, size: 16)
              else
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _calificar(pedido),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Row(
                      children: [
                        Icon(Icons.star_outline_rounded, size: 16, color: AppColors.goldDark),
                        SizedBox(width: 3),
                        Text(
                          'Calificar',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.goldDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _estrellas(int valor, {double size = 16}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        5,
        (i) => Icon(
          i < valor ? Icons.star_rounded : Icons.star_outline_rounded,
          size: size,
          color: i < valor ? AppColors.gold : AppColors.borderColor,
        ),
      ),
    );
  }

  /// Hoja inferior para calificar el servicio de un pedido entregado
  void _calificar(Map<String, dynamic> pedido) {
    int seleccion = 0;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SheetHandle(),
                    const Text(
                      '¿Cómo te fue?',
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${pedido['prenda']} · ${pedido['taller']}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (i) {
                        final activa = i < seleccion;
                        return IconButton(
                          onPressed: () => setSheetState(() => seleccion = i + 1),
                          iconSize: 38,
                          icon: Icon(
                            activa ? Icons.star_rounded : Icons.star_outline_rounded,
                            color: activa ? AppColors.gold : AppColors.borderColor,
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: seleccion == 0
                            ? null
                            : () {
                                setState(() => pedido['calificacion'] = seleccion);
                                Navigator.pop(sheetContext);
                                ScaffoldMessenger.of(this.context).showSnackBar(
                                  const SnackBar(
                                    content: Text('¡Gracias por tu calificación!'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryGreen,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Enviar calificación'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
