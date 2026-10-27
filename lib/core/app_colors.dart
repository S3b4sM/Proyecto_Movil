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
  static const Color warning = Color(0xFFB45309);
  static const Color textoGris = Color(0xFF64748B);
  static const Color fondo = Color(0xFFF8FAFC);
  static const Color error = Color(0xFFDC2626);
  static const Color textoOscuro = Color(0xFF0F172A);
  static const Color borde = Color(0xFFE2E8F0);
  static const Color verde = Color(0xFF1A4331);
  static const Color verdeClaro = Color(0xFF2D6A4F);
  static const Color verdeSuave = Color(0xFFE8F1EC);

  /// Color de texto/ícono según el estado de un pedido.
  static Color estado(String estado) {
    switch (estado) {
      case 'En Confección':
        return const Color(0xFF15803D);
      case 'En Proceso':
        return warning;
      case 'Listo para entrega':
      case 'Entregado':
        return const Color(0xFF1E40AF);
      default:
        return const Color(0xFF475569);
    }
  }

  /// Color de fondo según el estado de un pedido.
  static Color estadoFondo(String estado) {
    switch (estado) {
      case 'En Confección':
        return const Color(0xFFDCFCE7);
      case 'En Proceso':
        return const Color(0xFFFEF3C7);
      case 'Listo para entrega':
      case 'Entregado':
        return const Color(0xFFDBEAFE);
      default:
        return mutedBg;
    }
  }
}
