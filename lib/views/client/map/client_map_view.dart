import 'package:flutter/material.dart';
import '../widgets/mapa.dart'; 
import '../orders/solicitar_pedido_view.dart';

class ClientMapView extends StatefulWidget {
  const ClientMapView({super.key});

  @override
  State<ClientMapView> createState() => _ClientMapViewState();
}

class _ClientMapViewState extends State<ClientMapView> {
  final Color primaryGreen = const Color(0xFF1A4331);

  final List<Map<String, dynamic>> _sastres = [
    {
      'id': '120d6f59-2d1e-49b6-8f43-b450791df889', 
      'nombre': 'El Taller de Don Manuel',
      'descripcion': 'Alta Sastrería & Trajes a Medida',
      'rating': 4.9,
      'reviews': 142,
      'distancia': '0.8 km',
    },
    {
      'id': 'a5e9bcda-5e4a-4fef-89e4-21c0937d5e7f',
      'nombre': 'Sastrería & Modas Camila',
      'descripcion': 'Vestidos de Gala y Entalles',
      'rating': 4.8,
      'reviews': 98,
      'distancia': '1.2 km',
    },
  ];

  void _abrirSastreria(Map<String, dynamic> sastre) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SolicitarPedidoView(
          tallerId: sastre['id'],
          tallerNombre: sastre['nombre'],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Container(
              color: const Color(0xFFE2E8F0),
              child: const Center(
                child: Text('Aquí irá Google Maps o Mapbox', style: TextStyle(color: Colors.grey)),
              ),
            ),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: BarradeBusqueda(
                context: context,
                primaryGreen: primaryGreen,
                textGrey: const Color(0xFF64748B),
                textDark: const Color(0xFF0F172A),
              ),
            ),
          ),

          DraggableScrollableSheet(
            initialChildSize: 0.4,
            minChildSize: 0.15,
            maxChildSize: 0.8,
            builder: (context, scrollController) {
              return Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: [
                    BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, -2))
                  ],
                ),
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(20),
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 20),
                        decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(4)),
                      ),
                    ),
                    
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Sastres cercanos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(12)),
                          child: Text('${_sastres.length} disponibles', style: const TextStyle(fontSize: 12, color: Color(0xFF475569), fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    ..._sastres.map((sastre) => _buildSastreCard(sastre)),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSastreCard(Map<String, dynamic> sastre) {
    return GestureDetector(
      onTap: () => _abrirSastreria(sastre),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.storefront_outlined, color: Color(0xFF0F172A)),
            ),
            const SizedBox(width: 12),
            
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sastre['nombre'],
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF0F172A)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    sastre['descripcion'],
                    style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.star, color: Color(0xFFF59E0B), size: 14),
                      const SizedBox(width: 4),
                      Text('${sastre['rating']} ', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      Text('(${sastre['reviews']}) • ', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                      const Icon(Icons.location_on_outlined, size: 12, color: Color(0xFF64748B)),
                      Text(' ${sastre['distancia']}', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                    ],
                  )
                ],
              ),
            ),
            
            // Etiqueta Abierto
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Container(width: 6, height: 6, decoration: const BoxDecoration(color: Color(0xFF22C55E), shape: BoxShape.circle)),
                  const SizedBox(width: 4),
                  const Text('Abierto', style: TextStyle(fontSize: 11, color: Color(0xFF166534), fontWeight: FontWeight.bold)),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}