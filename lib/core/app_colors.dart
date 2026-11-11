import 'package:flutter/material.dart';

/// Paleta de colores de la app: "Holst", verdes salvia sobre marfil, con
/// el verde musgo como color de la marca. Los nombres de siempre
/// (primaryGreen, gold, bgColor...) apuntan a los tonos de la paleta, así
/// todas las vistas usan los mismos colores.
class AppColors {
  AppColors._();

  // ---- Paleta Holst (de oscuro a claro) ----
  /// #314C3B: marca, barra inferior, botones principales, títulos.
  static const Color musgo = Color(0xFF314C3B);

  /// #4C6B55: botones secundarios e íconos activos.
  static const Color bosque = Color(0xFF4C6B55);

  /// #6D8C73: acentos, enlaces, detalles.
  static const Color salvia = Color(0xFF6D8C73);

  /// #92AA97: íconos suaves y texto secundario sobre fondo oscuro.
  static const Color eucalipto = Color(0xFF92AA97);

  /// #BDC9B8: bordes, chips y selecciones.
  static const Color niebla = Color(0xFFBDC9B8);

  /// #E2DED2: tarjetas y superficies.
  static const Color lino = Color(0xFFE2DED2);

  /// #F7F3EA: fondo general de la app.
  static const Color marfil = Color(0xFFF7F3EA);

  // ---- Roles (nombres que usa todo el proyecto) ----
  static const Color primaryGreen = musgo;
  static const Color accentGreen = bosque;
  static const Color lightGreen = Color(0xFFE6E9DE);
  static const Color gold = salvia;
  static const Color goldDark = bosque;
  static const Color cream = marfil;
  static const Color textDark = Color(0xFF1E2A22);
  static const Color textGrey = Color(0xFF6E776C);
  static const Color bgColor = marfil;
  static const Color borderColor = lino;
  static const Color mutedBg = Color(0xFFEDE9DF);

  // Estados: suavizados para combinar con la paleta, pero distinguibles
  static const Color danger = Color(0xFFB4483C);
  static const Color dangerLight = Color(0xFFF6E3DE);
  static const Color warning = Color(0xFFA8762A);
  static const Color warningLight = Color(0xFFF5EBD6);
  static const Color success = Color(0xFF3F7A50);
  static const Color successLight = Color(0xFFE1ECDF);
  static const Color info = Color(0xFF4A6378);
  static const Color infoLight = Color(0xFFE2E8ED);
  static const Color purple = Color(0xFF6E5A7E);
  static const Color purpleLight = Color(0xFFECE6F0);

  // Aliases en español para retrocompatibilidad con vistas legacy
  static const Color verde = primaryGreen;
  static const Color verdeOscuro = primaryGreen;
  static const Color verdeClaro = lightGreen;
  static const Color verdeSuave = lightGreen;
  static const Color verdeEsmeralda = primaryGreen;
  static const Color textoOscuro = textDark;
  static const Color textoGris = textGrey;
  static const Color fondo = bgColor;
  static const Color borde = borderColor;
  static const Color error = danger;
  static const Color dorado = gold;
  static const Color blanco = Colors.white;
  static const Color grisClaro = mutedBg;
  static const Color advertencia = warning;

  /// Color de texto/ícono según el estado de un pedido.
  static Color estado(String estado) {
    switch (estado) {
      case 'En Confección':
      case 'terminado':
        return success;
      case 'En Proceso':
      case 'en_proceso':
      case 'pendiente':
        return warning;
      case 'Listo para entrega':
      case 'Entregado':
      case 'entregado':
        return info;
      default:
        return textGrey;
    }
  }

  /// Color de fondo según el estado de un pedido.
  static Color estadoFondo(String estado) {
    switch (estado) {
      case 'En Confección':
      case 'terminado':
        return successLight;
      case 'En Proceso':
      case 'en_proceso':
      case 'pendiente':
        return warningLight;
      case 'Listo para entrega':
      case 'Entregado':
      case 'entregado':
        return infoLight;
      default:
        return mutedBg;
    }
  }
}
