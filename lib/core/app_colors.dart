import 'package:flutter/material.dart';

/// Paleta de colores compartida por las vistas de la app.
class AppColors {
  AppColors._();

  static const Color primaryGreen = Color(0xFF1A4331);
  static const Color accentGreen = Color(0xFF2D6A4F);
  static const Color lightGreen = Color(0xFFE8F5E9);
  static const Color gold = Color(0xFFD4A373);
  static const Color goldDark = Color(0xFF8B5E34);
  static const Color cream = Color(0xFFFDF6EE);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGrey = Color(0xFF64748B);
  static const Color bgColor = Color(0xFFF8FAFC);
  static const Color borderColor = Color(0xFFE2E8F0);
  static const Color mutedBg = Color(0xFFF1F5F9);
  static const Color danger = Color(0xFFDC2626);
  static const Color dangerLight = Color(0xFFFEE2E2);
  static const Color warning = Color(0xFFB45309);
  static const Color warningLight = Color(0xFFFEF3C7);
  static const Color success = Color(0xFF15803D);
  static const Color successLight = Color(0xFFDCFCE7);
  static const Color info = Color(0xFF1E40AF);
  static const Color infoLight = Color(0xFFDBEAFE);
  static const Color purple = Color(0xFF7C3AED);
  static const Color purpleLight = Color(0xFFF3E8FF);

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
