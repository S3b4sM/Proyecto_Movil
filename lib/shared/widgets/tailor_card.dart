import 'package:flutter/material.dart';

/// Tarjeta para mostrar el resumen de una sastrería o sastre en listas y búsquedas.
class TailorCard extends StatelessWidget {
  final String name;
  final String category;
  final String distance;
  final double rating;
  final int reviewsCount;
  final bool isOpen;
  final VoidCallback? onTap;

  const TailorCard({
    super.key,
    required this.name,
    required this.category,
    required this.distance,
    required this.rating,
    required this.reviewsCount,
    this.isOpen = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color(0xFF314C3B);
    const textDark = Color(0xFF1E2A22);
    const textGrey = Color(0xFF6E776C);
    const borderColor = Color(0xFFE2DED2);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16.0),
      child: Container(
        padding: const EdgeInsets.all(14.0),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.0),
          border: Border.all(color: borderColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Imagen / Ícono representativo del taller a la izquierda
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: primaryGreen.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14.0),
              ),
              child: const Icon(
                Icons.storefront_outlined,
                color: primaryGreen,
                size: 28,
              ),
            ),
            const SizedBox(width: 14),

            // Información central
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: textDark,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: textGrey,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        color: Color(0xFFC08A2E),
                        size: 16,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        rating.toStringAsFixed(1),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: textDark,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '($reviewsCount)',
                        style: const TextStyle(
                          fontSize: 12,
                          color: textGrey,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6.0),
                        child: Text(
                          '•',
                          style: TextStyle(color: textGrey, fontSize: 12),
                        ),
                      ),
                      const Icon(
                        Icons.location_on_outlined,
                        size: 13,
                        color: textGrey,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        distance,
                        style: const TextStyle(
                          fontSize: 12,
                          color: textGrey,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),

            // Etiqueta de estado a la derecha (Abierto / Cerrado)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: isOpen
                    ? const Color(0xFFE1ECDF)
                    : const Color(0xFFEDE9DF),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: isOpen
                          ? const Color(0xFF16A34A)
                          : const Color(0xFF9AA096),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    isOpen ? 'Abierto' : 'Cerrado',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isOpen
                          ? const Color(0xFF15803D)
                          : const Color(0xFF6E776C),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
