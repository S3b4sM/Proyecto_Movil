import 'package:flutter/material.dart';
import 'package:modistapp/views/client/widgets/mapa.dart';
import '../../../shared/widgets/tailor_card.dart';

class ClientMapView extends StatelessWidget {
  const ClientMapView({super.key});

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color(0xFF1A4331);
    const textDark = Color(0xFF0F172A);
    const textGrey = Color(0xFF64748B);

    return Scaffold(
      body: Stack(
        children: [
          // 1. FONDO QUE SIMULA EL MAPA
          Positioned.fill(
            child: _buildMapBackground(),
          ),

          // 2. BARRA DE BÚSQUEDA FLOTANTE SUPERIOR
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              child: BarradeBusqueda(context: context, primaryGreen: primaryGreen, textGrey: textGrey, textDark: textDark),
            ),
          ),

          // 3. HOJA DESLIZABLE INFERIOR CON LISTA DE SASTRES (DraggableScrollableSheet)
          DraggableScrollableSheet(
            initialChildSize: 0.38,
            minChildSize: 0.16,
            maxChildSize: 0.88,
            snap: true,
            snapSizes: const [0.16, 0.38, 0.88],
            builder: (context, scrollController) {
              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24.0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 20,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 24.0),
                  children: [
                    // Indicador de arrastre superior
                    Center(
                      child: Container(
                        width: 44,
                        height: 5,
                        decoration: BoxDecoration(
                          color: const Color(0xFFCBD5E1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Encabezado de la lista
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Sastres cercanos',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: textDark,
                            fontFamily: 'Georgia',
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            '5 disponibles',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: textGrey,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Lista de sastrerías
                    const TailorCard(
                      name: 'El Taller de Don Manuel',
                      category: 'Alta Sastrería & Trajes a Medida',
                      distance: '0.8 km',
                      rating: 4.9,
                      reviewsCount: 142,
                      isOpen: true,
                    ),
                    const SizedBox(height: 12),

                    const TailorCard(
                      name: 'Sastrería & Modas Camila',
                      category: 'Vestidos de Gala y Entalles',
                      distance: '1.2 km',
                      rating: 4.8,
                      reviewsCount: 98,
                      isOpen: true,
                    ),
                    const SizedBox(height: 12),

                    const TailorCard(
                      name: 'Arreglos Rápidos El Diamante',
                      category: 'Ajustes, Bastas y Cremalleras',
                      distance: '1.7 km',
                      rating: 4.6,
                      reviewsCount: 65,
                      isOpen: false,
                    ),
                    const SizedBox(height: 12),

                    const TailorCard(
                      name: 'Confecciones & Sastrería París',
                      category: 'Camisas Ejecutivas y Pantalones',
                      distance: '2.4 km',
                      rating: 4.7,
                      reviewsCount: 110,
                      isOpen: true,
                    ),
                    const SizedBox(height: 12),

                    const TailorCard(
                      name: 'Boutique & Taller San Jorge',
                      category: 'Uniformes y Alta Costura',
                      distance: '3.1 km',
                      rating: 4.5,
                      reviewsCount: 43,
                      isOpen: false,
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Construye la simulación visual del mapa de fondo con cuadrículas y marcadores.
  Widget _buildMapBackground() {
    return Container(
      color: const Color(0xFFE9EEF0),
      child: Stack(
        children: [
          // Trama y cuadrícula de fondo simulando calles
          CustomPaint(
            size: Size.infinite,
            painter: _GridMapPainter(),
          ),

          // Ícono gigante translúcido de mapa en el centro
          Center(
            child: Icon(
              Icons.map_outlined,
              size: 200,
              color: Colors.blueGrey.withValues(alpha: 0.12),
            ),
          ),

          // Marcadores simulados en el mapa
          Positioned(
            top: 180,
            left: 70,
            child: _buildPin(title: 'Don Manuel', rating: '4.9', isHighlighted: true),
          ),
          Positioned(
            top: 240,
            right: 80,
            child: _buildPin(title: 'Camila', rating: '4.8'),
          ),
          Positioned(
            top: 320,
            left: 120,
            child: _buildPin(title: 'El Diamante', rating: '4.6'),
          ),

          // Marcador de ubicación del usuario
          const Positioned(
            top: 280,
            left: 200,
            child: _UserLocationMarker(),
          ),
        ],
      ),
    );
  }

  /// Pin flotante de taller en el mapa
  Widget _buildPin({
    required String title,
    required String rating,
    bool isHighlighted = false,
  }) {
    const primaryGreen = Color(0xFF1A4331);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: isHighlighted ? primaryGreen : Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.star_rounded,
                size: 13,
                color: isHighlighted ? const Color(0xFFFBBF24) : const Color(0xFFF59E0B),
              ),
              const SizedBox(width: 2),
              Text(
                rating,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: isHighlighted ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
            ],
          ),
        ),
        Icon(
          Icons.location_on,
          size: 32,
          color: isHighlighted ? primaryGreen : const Color(0xFF64748B),
        ),
      ],
    );
  }
}

/// Marcador circular de la ubicación del usuario actual
class _UserLocationMarker extends StatelessWidget {
  const _UserLocationMarker();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: const Color(0xFF3B82F6).withValues(alpha: 0.2),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: const Color(0xFF2563EB),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 4,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Painter que dibuja líneas y manzanas simulando una vista de mapa
class _GridMapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final roadPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 14
      ..style = PaintingStyle.stroke;

    final secondaryRoadPaint = Paint()
      ..color = const Color(0xFFDFE6E9)
      ..strokeWidth = 6
      ..style = PaintingStyle.stroke;

    // Calles principales horizontales y diagonales
    final path = Path()
      ..moveTo(0, size.height * 0.25)
      ..lineTo(size.width, size.height * 0.35)
      ..moveTo(0, size.height * 0.55)
      ..lineTo(size.width, size.height * 0.45);

    // Calles verticales
    final verticalPath = Path()
      ..moveTo(size.width * 0.3, 0)
      ..lineTo(size.width * 0.35, size.height)
      ..moveTo(size.width * 0.7, 0)
      ..lineTo(size.width * 0.65, size.height);

    canvas.drawPath(path, roadPaint);
    canvas.drawPath(verticalPath, roadPaint);
    canvas.drawPath(path, secondaryRoadPaint);
    canvas.drawPath(verticalPath, secondaryRoadPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
