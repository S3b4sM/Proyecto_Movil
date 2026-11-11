import 'package:flutter/material.dart';

import '../../../../core/app_colors.dart';
import '../../widgets/order_detail_sheet.dart';

/// Componentes visuales compartidos por las hojas del perfil del cliente.
class ProfileUI {
  ProfileUI._();

  /// Abre una hoja inferior alta con título, subtítulo y contenido desplazable.
  /// El contenido se ajusta al teclado.
  static Future<T?> showSheet<T>(
    BuildContext context, {
    required String titulo,
    String? subtitulo,
    Widget? accion,
    required Widget Function(BuildContext sheetContext, StateSetter setSheet)
    builder,
    Widget Function(BuildContext sheetContext, StateSetter setSheet)? pie,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheet) {
            final media = MediaQuery.of(sheetContext);
            return Padding(
              padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: media.size.height * 0.92,
                ),
                child: SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SheetHandle(),
                            Row(
                              children: [
                                Expanded(child: titulos(titulo, subtitulo)),
                                ?accion,
                              ],
                            ),
                            const SizedBox(height: 14),
                          ],
                        ),
                      ),
                      Flexible(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                          child: builder(sheetContext, setSheet),
                        ),
                      ),
                      if (pie != null)
                        Container(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                          decoration: const BoxDecoration(
                            border: Border(
                              top: BorderSide(color: AppColors.borderColor),
                            ),
                          ),
                          child: pie(sheetContext, setSheet),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  static Widget titulos(String titulo, String? subtitulo) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: const TextStyle(
            fontFamily: 'Cormorant',
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        if (subtitulo != null) ...[
          const SizedBox(height: 3),
          Text(
            subtitulo,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.textGrey,
              height: 1.3,
            ),
          ),
        ],
      ],
    );
  }

  static InputDecoration input(
    String label, {
    String? hint,
    IconData? icono,
    String? sufijo,
  }) {
    OutlineInputBorder borde(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c),
    );

    return InputDecoration(
      labelText: label,
      hintText: hint,
      suffixText: sufijo,
      prefixIcon: icono == null
          ? null
          : Icon(icono, size: 20, color: AppColors.textGrey),
      labelStyle: const TextStyle(fontSize: 13.5, color: AppColors.textGrey),
      floatingLabelStyle: const TextStyle(
        color: AppColors.primaryGreen,
        fontWeight: FontWeight.w600,
      ),
      hintStyle: const TextStyle(fontSize: 13.5, color: Color(0xFF9AA096)),
      filled: true,
      fillColor: AppColors.bgColor,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: borde(AppColors.borderColor),
      enabledBorder: borde(AppColors.borderColor),
      focusedBorder: borde(AppColors.primaryGreen),
      errorBorder: borde(AppColors.danger),
      focusedErrorBorder: borde(AppColors.danger),
    );
  }

  static Widget botonPrincipal({
    required String texto,
    required VoidCallback? onPressed,
    bool cargando = false,
    IconData? icono,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: FilledButton(
        onPressed: cargando ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryGreen,
          disabledBackgroundColor: AppColors.primaryGreen.withValues(
            alpha: 0.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: cargando
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icono != null) ...[
                    Icon(icono, size: 19),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    texto,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  static void aviso(BuildContext context, String texto, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(texto),
          behavior: SnackBarBehavior.floating,
          backgroundColor: error ? AppColors.danger : AppColors.primaryGreen,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  static Future<bool> confirmar(
    BuildContext context, {
    required String titulo,
    required String mensaje,
    required String confirmar,
    bool destructivo = true,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          titulo,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        content: Text(
          mensaje,
          style: const TextStyle(
            fontSize: 14,
            color: AppColors.textGrey,
            height: 1.4,
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'Cancelar',
              style: TextStyle(
                color: AppColors.textGrey,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: destructivo
                  ? AppColors.danger
                  : AppColors.primaryGreen,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              confirmar,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    return ok == true;
  }

  /// Selector tipo segmento (por ejemplo Dama / Caballero)
  static Widget segmento<T>({
    required List<(T, String, IconData)> opciones,
    required T valor,
    required ValueChanged<T> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderColor),
      ),
      child: Row(
        children: opciones.map((o) {
          final activo = o.$1 == valor;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(o.$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: activo ? AppColors.primaryGreen : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      o.$3,
                      size: 18,
                      color: activo ? Colors.white : AppColors.textGrey,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      o.$2,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: activo ? Colors.white : AppColors.textGrey,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  /// Ícono cuadrado de color suave usado en tarjetas y menús
  static Widget iconoSuave(
    IconData icono, {
    Color color = AppColors.primaryGreen,
    double size = 40,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icono, color: color, size: size * 0.5),
    );
  }
}
