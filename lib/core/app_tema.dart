import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Tipografías de la marca (incluidas en lib/assets/fonts).
class AppFuentes {
  AppFuentes._();

  /// Mayúsculas romanas para el nombre "MODISTAPP".
  static const marca = 'Cinzel';

  /// Serif editorial para títulos y números grandes.
  static const titulos = 'Cormorant';

  /// Sans limpia para textos, botones y etiquetas.
  static const texto = 'Jost';
}

/// Estilos de texto que se repiten: títulos serif y etiquetas pequeñas en
/// mayúsculas espaciadas, como en las revistas de moda.
class AppTextos {
  AppTextos._();

  /// Título de pantalla o sección grande ("Ceremonial matcha").
  static const titulo = TextStyle(
    fontFamily: AppFuentes.titulos,
    fontSize: 28,
    fontWeight: FontWeight.w600,
    height: 1.1,
    color: AppColors.textDark,
  );

  /// Subtítulo serif de tarjetas y secciones.
  static const subtitulo = TextStyle(
    fontFamily: AppFuentes.titulos,
    fontSize: 21,
    fontWeight: FontWeight.w600,
    height: 1.15,
    color: AppColors.textDark,
  );

  /// Etiqueta corta en mayúsculas ("EXPLORA LA COLECCIÓN").
  static const etiqueta = TextStyle(
    fontFamily: AppFuentes.texto,
    fontSize: 11.5,
    fontWeight: FontWeight.w500,
    letterSpacing: 1.6,
    color: AppColors.textDark,
  );

  /// Etiqueta más pequeña y tenue ("VER TODO", fechas).
  static const etiquetaSuave = TextStyle(
    fontFamily: AppFuentes.texto,
    fontSize: 10.5,
    fontWeight: FontWeight.w500,
    letterSpacing: 1.4,
    color: AppColors.textGrey,
  );

  static const cuerpo = TextStyle(
    fontFamily: AppFuentes.texto,
    fontSize: 14,
    height: 1.45,
    color: AppColors.textDark,
  );
}

/// Tema de Material para toda la app: fondo marfil, verde musgo y
/// tipografía Jost, con títulos serif. Sin sombras pesadas y con esquinas
/// poco redondeadas, al estilo editorial.
ThemeData temaModistapp() {
  const radio = 10.0;
  final esquema = ColorScheme.fromSeed(
    seedColor: AppColors.musgo,
    primary: AppColors.musgo,
    onPrimary: AppColors.marfil,
    secondary: AppColors.salvia,
    onSecondary: Colors.white,
    surface: AppColors.marfil,
    onSurface: AppColors.textDark,
    error: AppColors.danger,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: esquema,
    fontFamily: AppFuentes.texto,
    scaffoldBackgroundColor: AppColors.marfil,
    canvasColor: AppColors.marfil,
    splashFactory: InkSparkle.splashFactory,
  );

  final textos = base.textTheme.apply(
    bodyColor: AppColors.textDark,
    displayColor: AppColors.textDark,
    fontFamily: AppFuentes.texto,
  );

  return base.copyWith(
    textTheme: textos.copyWith(
      displayLarge: textos.displayLarge?.copyWith(fontFamily: AppFuentes.titulos, fontWeight: FontWeight.w600),
      displayMedium: textos.displayMedium?.copyWith(fontFamily: AppFuentes.titulos, fontWeight: FontWeight.w600),
      displaySmall: textos.displaySmall?.copyWith(fontFamily: AppFuentes.titulos, fontWeight: FontWeight.w600),
      headlineLarge: textos.headlineLarge?.copyWith(fontFamily: AppFuentes.titulos, fontWeight: FontWeight.w600),
      headlineMedium: textos.headlineMedium?.copyWith(fontFamily: AppFuentes.titulos, fontWeight: FontWeight.w600),
      headlineSmall: textos.headlineSmall?.copyWith(fontFamily: AppFuentes.titulos, fontWeight: FontWeight.w600),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.marfil,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.textDark,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontFamily: AppFuentes.titulos,
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: AppColors.textDark,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.musgo,
        foregroundColor: AppColors.marfil,
        textStyle: const TextStyle(fontFamily: AppFuentes.texto, fontWeight: FontWeight.w600, letterSpacing: 0.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radio)),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.musgo,
        foregroundColor: AppColors.marfil,
        elevation: 0,
        textStyle: const TextStyle(fontFamily: AppFuentes.texto, fontWeight: FontWeight.w600, letterSpacing: 0.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radio)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.musgo,
        side: const BorderSide(color: AppColors.musgo),
        textStyle: const TextStyle(fontFamily: AppFuentes.texto, fontWeight: FontWeight.w600, letterSpacing: 0.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radio)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.bosque,
        textStyle: const TextStyle(fontFamily: AppFuentes.texto, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      hintStyle: const TextStyle(color: AppColors.textGrey),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radio),
        borderSide: const BorderSide(color: AppColors.lino),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radio),
        borderSide: const BorderSide(color: AppColors.lino),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radio),
        borderSide: const BorderSide(color: AppColors.musgo, width: 1.4),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: Colors.white,
      selectedColor: AppColors.lightGreen,
      side: const BorderSide(color: AppColors.lino),
      labelStyle: const TextStyle(fontFamily: AppFuentes.texto, color: AppColors.textDark),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.lino),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.marfil,
      surfaceTintColor: Colors.transparent,
      showDragHandle: false,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.marfil,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: const TextStyle(
        fontFamily: AppFuentes.titulos,
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: AppColors.textDark,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.musgo,
      contentTextStyle: const TextStyle(fontFamily: AppFuentes.texto, color: AppColors.marfil),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radio)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.musgo),
    dividerTheme: const DividerThemeData(color: AppColors.lino, thickness: 1),
    datePickerTheme: const DatePickerThemeData(
      backgroundColor: AppColors.marfil,
      surfaceTintColor: Colors.transparent,
      headerBackgroundColor: AppColors.musgo,
      headerForegroundColor: AppColors.marfil,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (estados) => estados.contains(WidgetState.selected) ? AppColors.marfil : AppColors.niebla,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (estados) => estados.contains(WidgetState.selected) ? AppColors.musgo : AppColors.lino,
      ),
    ),
  );
}
