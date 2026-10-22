import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Vista de Inicio del Cliente: Panel de control con pedidos en curso y sastrerías asociadas.
class ClientHomeView extends StatefulWidget {
  const ClientHomeView({super.key});

  @override
  State<ClientHomeView> createState() => _ClientHomeViewState();
}

class _ClientHomeViewState extends State<ClientHomeView> {
  static const Color primaryGreen = Color(0xFF1A4331);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGrey = Color(0xFF64748B);
  static const Color bgColor = Color(0xFFF8FAFC);
  static const Color borderColor = Color(0xFFE2E8F0);

  // Mock data: Pedidos en curso del cliente
  final List<Map<String, dynamic>> _pedidosEnCurso = [
    {
      'prenda': 'Traje Azul Marino',
      'taller': 'Sastrería La Elegancia',
      'estado': 'En Confección',
      'fechaEntrega': '28 Oct 2026',
      'icono': Icons.checkroom_outlined,
    },
    {
      'prenda': 'Camisa de Lino Blanco',
      'taller': 'El Taller de Don Manuel',
      'estado': 'En Proceso',
      'fechaEntrega': '02 Nov 2026',
      'icono': Icons.dry_cleaning_outlined,
    },
    {
      'prenda': 'Ajuste de Vestido de Gala',
      'taller': 'Sastrería & Modas Camila',
      'estado': 'En Confección',
      'fechaEntrega': '05 Nov 2026',
      'icono': Icons.straighten_outlined,
    },
  ];

  // Mock data: Talleres asociados con el cliente (por pedidos previos o activos)
  final List<Map<String, String>> _misTalleres = [
    {
      'nombre': 'El Taller de Don Manuel',
      'especialidad': 'Alta Sastrería',
    },
    {
      'nombre': 'Sastrería La Elegancia',
      'especialidad': 'Trajes a Medida',
    },
    {
      'nombre': 'Sastrería & Modas Camila',
      'especialidad': 'Vestidos y Entalles',
    },
    {
      'nombre': 'Confecciones París',
      'especialidad': 'Camisería Fina',
    },
    {
      'nombre': 'Arreglos El Diamante',
      'especialidad': 'Ajustes Rápidos',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final rawName = user?.userMetadata?['full_name'] as String?;
    final firstName = (rawName != null && rawName.trim().isNotEmpty)
        ? rawName.trim().split(' ').first
        : 'Cliente';

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ==========================================
              // ENCABEZADO: SALUDO DINÁMICO Y NOTIFICACIONES
              // ==========================================
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hola, $firstName 👋',
                          style: const TextStyle(
                            fontFamily: 'Georgia',
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: textDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Sigue tus prendas a medida y pedidos activos.',
                          style: TextStyle(
                            fontSize: 13,
                            color: textGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: borderColor),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: IconButton(
                      icon: const Icon(
                        Icons.notifications_none_outlined,
                        color: textDark,
                        size: 24,
                      ),
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('No tienes notificaciones pendientes'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 28),

              // ==========================================
              // SECCIÓN: TUS PEDIDOS EN CURSO
              // ==========================================
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Tus Pedidos en Curso',
                    style: TextStyle(
                      fontFamily: 'Georgia',
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: textDark,
                    ),
                  ),
                  Text(
                    '${_pedidosEnCurso.length} activos',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: primaryGreen,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              SizedBox(
                height: 145,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  itemCount: _pedidosEnCurso.length,
                  itemBuilder: (context, index) {
                    final pedido = _pedidosEnCurso[index];
                    return _buildOrderCard(pedido);
                  },
                ),
              ),

              const SizedBox(height: 32),

              // ==========================================
              // SECCIÓN: TUS SASTRES / TALLERES (RELACIÓN CLIENTE-TALLER)
              // ==========================================
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Tus Sastres / Talleres',
                    style: TextStyle(
                      fontFamily: 'Georgia',
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: textDark,
                    ),
                  ),
                  Text(
                    '${_misTalleres.length} talleres',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: textGrey,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              SizedBox(
                height: 110,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  itemCount: _misTalleres.length,
                  itemBuilder: (context, index) {
                    final taller = _misTalleres[index];
                    return _buildTailorItem(taller);
                  },
                ),
              ),

              const SizedBox(height: 28),

              // ==========================================
              // BANNER INFORMATIVO / ACCIÓN RÁPIDA
              // ==========================================
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18.0),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      primaryGreen,
                      primaryGreen.withValues(alpha: 0.85),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18.0),
                  boxShadow: [
                    BoxShadow(
                      color: primaryGreen.withValues(alpha: 0.25),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12.0),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.map_outlined,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '¿Buscas un nuevo taller?',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Explora el mapa y encuentra sastres expertos cerca de ti.',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  /// Tarjeta horizontal para la sección "Tus Pedidos en Curso"
  Widget _buildOrderCard(Map<String, dynamic> pedido) {
    return Container(
      width: 260,
      margin: const EdgeInsets.only(right: 14.0),
      padding: const EdgeInsets.all(14.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Fila superior: Nombre de la prenda y Chip de estado
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pedido['prenda'] as String,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      pedido['taller'] as String,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: textGrey,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: primaryGreen,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  pedido['estado'] as String,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          // Fila inferior: Fecha de entrega estimada
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 13,
                  color: textGrey,
                ),
                const SizedBox(width: 6),
                Text(
                  'Entrega estimada: ${pedido['fechaEntrega']}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: textDark,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Elemento para la lista horizontal "Tus Sastres / Talleres"
  Widget _buildTailorItem(Map<String, String> taller) {
    return Container(
      width: 82,
      margin: const EdgeInsets.only(right: 14.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Avatar del taller con fondo verde claro
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: const Color(0xFFE8F5E9),
              shape: BoxShape.circle,
              border: Border.all(
                color: primaryGreen.withValues(alpha: 0.15),
                width: 1.5,
              ),
            ),
            child: const Center(
              child: Icon(
                Icons.storefront_outlined,
                color: primaryGreen,
                size: 28,
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Nombre del taller truncado a 1 línea
          Text(
            taller['nombre'] ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: textDark,
            ),
          ),
        ],
      ),
    );
  }
}
