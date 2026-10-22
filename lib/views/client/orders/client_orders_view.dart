import 'package:flutter/material.dart';

/// Vista de Pedidos del Cliente: Pestañas para pedidos activos e historial.
class ClientOrdersView extends StatelessWidget {
  const ClientOrdersView({super.key});

  static const Color primaryGreen = Color(0xFF1A4331);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGrey = Color(0xFF64748B);
  static const Color bgColor = Color(0xFFF8FAFC);
  static const Color borderColor = Color(0xFFE2E8F0);

  // Mock data: Pedidos activos
  static const List<Map<String, dynamic>> _pedidosActivos = [
    {
      'id': 'PED-1024',
      'prenda': 'Traje Azul Marino',
      'tipo': 'Alta Sastrería (2 piezas)',
      'taller': 'Sastrería La Elegancia',
      'fechaEntrega': '28 Oct 2026',
      'costo': '\$ 420.000',
      'estado': 'En Confección',
      'colorEstado': Color(0xFF15803D),
      'bgEstado': Color(0xFFDCFCE7),
    },
    {
      'id': 'PED-1029',
      'prenda': 'Camisa de Lino Blanco',
      'tipo': 'Camisería a Medida',
      'taller': 'El Taller de Don Manuel',
      'fechaEntrega': '02 Nov 2026',
      'costo': '\$ 130.000',
      'estado': 'En Proceso',
      'colorEstado': Color(0xFFB45309),
      'bgEstado': Color(0xFFFEF3C7),
    },
    {
      'id': 'PED-1033',
      'prenda': 'Ajuste de Vestido de Gala',
      'tipo': 'Entalle y Bastas',
      'taller': 'Sastrería & Modas Camila',
      'fechaEntrega': '05 Nov 2026',
      'costo': '\$ 65.000',
      'estado': 'Pendiente',
      'colorEstado': Color(0xFF475569),
      'bgEstado': Color(0xFFF1F5F9),
    },
  ];

  // Mock data: Historial de pedidos completados
  static const List<Map<String, dynamic>> _pedidosHistorial = [
    {
      'id': 'PED-0980',
      'prenda': 'Pantalón de Paño Gris',
      'tipo': 'Corte Clásico',
      'taller': 'El Taller de Don Manuel',
      'fechaEntrega': '15 Sep 2026',
      'costo': '\$ 150.000',
      'estado': 'Entregado',
      'colorEstado': Color(0xFF1E40AF),
      'bgEstado': Color(0xFFDBEAFE),
    },
    {
      'id': 'PED-0912',
      'prenda': 'Saco Deportivo Marrón',
      'tipo': 'Saco Casual a Medida',
      'taller': 'Sastrería La Elegancia',
      'fechaEntrega': '04 Ago 2026',
      'costo': '\$ 310.000',
      'estado': 'Entregado',
      'colorEstado': Color(0xFF1E40AF),
      'bgEstado': Color(0xFFDBEAFE),
    },
    {
      'id': 'PED-0854',
      'prenda': 'Ajuste de Cintura Pantalones (x2)',
      'tipo': 'Arreglo Rápido',
      'taller': 'Arreglos El Diamante',
      'fechaEntrega': '12 Jun 2026',
      'costo': '\$ 40.000',
      'estado': 'Entregado',
      'colorEstado': Color(0xFF1E40AF),
      'bgEstado': Color(0xFFDBEAFE),
    },
  ];

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          title: const Text(
            'Mis Pedidos',
            style: TextStyle(
              fontFamily: 'Georgia',
              fontWeight: FontWeight.bold,
              color: textDark,
              fontSize: 20,
            ),
          ),
          centerTitle: true,
          backgroundColor: Colors.white,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(48),
            child: Container(
              height: 48,
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: borderColor, width: 1),
                ),
              ),
              child: const TabBar(
                indicatorColor: primaryGreen,
                indicatorWeight: 3,
                labelColor: primaryGreen,
                unselectedLabelColor: textGrey,
                labelStyle: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
                unselectedLabelStyle: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.normal,
                ),
                tabs: [
                  Tab(text: 'Activos'),
                  Tab(text: 'Historial'),
                ],
              ),
            ),
          ),
        ),
        body: TabBarView(
          children: [
            // Pestaña 1: Activos
            _buildOrdersList(_pedidosActivos, isHistory: false),

            // Pestaña 2: Historial
            _buildOrdersList(_pedidosHistorial, isHistory: true),
          ],
        ),
      ),
    );
  }

  /// Construye la lista de pedidos para cada pestaña
  Widget _buildOrdersList(List<Map<String, dynamic>> orders, {required bool isHistory}) {
    if (orders.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 64,
              color: textGrey.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 12),
            Text(
              isHistory ? 'Aún no tienes pedidos pasados' : 'No tienes pedidos en curso',
              style: const TextStyle(
                fontSize: 15,
                color: textGrey,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 20.0),
      itemCount: orders.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, index) {
        final order = orders[index];
        return _buildOrderItem(order);
      },
    );
  }

  /// Tarjeta de cada pedido
  Widget _buildOrderItem(Map<String, dynamic> order) {
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Fila cabecera: ID del pedido y Chip de estado
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                order['id'] as String,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: textGrey,
                  letterSpacing: 0.5,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: order['bgEstado'] as Color,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  order['estado'] as String,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: order['colorEstado'] as Color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Título de la prenda
          Text(
            order['prenda'] as String,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: textDark,
            ),
          ),
          const SizedBox(height: 3),

          // Tipo de prenda
          Text(
            order['tipo'] as String,
            style: const TextStyle(
              fontSize: 13,
              color: textGrey,
            ),
          ),
          const SizedBox(height: 12),

          const Divider(height: 1, color: borderColor),
          const SizedBox(height: 12),

          // Fila inferior: Taller, fecha y precio
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.storefront_outlined,
                          size: 14,
                          color: primaryGreen,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            order['taller'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: textDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 13,
                          color: textGrey,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Entrega: ${order['fechaEntrega']}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: textGrey,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Text(
                order['costo'] as String,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: primaryGreen,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
