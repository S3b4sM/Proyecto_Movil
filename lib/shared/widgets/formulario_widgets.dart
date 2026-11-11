import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import '../../core/formatos.dart';

// Piezas de interfaz compartidas por los formularios (pedidos, pagos,
// perfil): hoja inferior, campos, selector de fecha y botón de guardar.

/// Contenedor de hoja inferior con título, botón de cerrar y teclado.
class HojaInferior extends StatelessWidget {
  final String titulo;
  final Widget child;

  const HojaInferior({super.key, required this.titulo, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      padding: EdgeInsets.only(
        top: 12,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borde,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    titulo,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textoOscuro,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: AppColors.textoGris),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

/// Mensaje centrado dentro de una hoja (vacío, error), con acción opcional.
class MensajeHoja extends StatelessWidget {
  final IconData icono;
  final String texto;
  final String? accion;
  final VoidCallback? onAccion;

  const MensajeHoja({
    super.key,
    required this.icono,
    required this.texto,
    this.accion,
    this.onAccion,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: AppColors.verdeSuave,
              shape: BoxShape.circle,
            ),
            child: Icon(icono, color: AppColors.verde),
          ),
          const SizedBox(height: 14),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textoGris, height: 1.4),
          ),
          if (accion != null) ...[
            const SizedBox(height: 12),
            TextButton(
              onPressed: onAccion,
              style: TextButton.styleFrom(foregroundColor: AppColors.verde),
              child: Text(accion!),
            ),
          ],
        ],
      ),
    );
  }
}

InputDecoration decoracionCampo(String etiqueta, IconData icono) {
  OutlineInputBorder borde(Color color, [double ancho = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: color, width: ancho),
      );

  return InputDecoration(
    labelText: etiqueta,
    prefixIcon: Icon(icono, color: AppColors.textoGris, size: 20),
    filled: true,
    fillColor: Colors.white,
    border: borde(AppColors.borde),
    enabledBorder: borde(AppColors.borde),
    focusedBorder: borde(AppColors.verde, 1.5),
  );
}

/// Convierte el texto del campo de precio ("350000") a número.
double parsearPrecio(String texto) =>
    double.tryParse(texto.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

String? validarPrecio(String? texto) {
  if (texto == null || texto.trim().isEmpty) return 'Indica el precio';
  return null;
}

/// Calendario para la fecha de entrega: los días antes de hoy +
/// [diasMinimos] salen bloqueados. [actual] (la fecha que ya tenía el
/// pedido) se puede conservar aunque quede antes.
Future<DateTime?> elegirFechaEntrega(
  BuildContext context, {
  DateTime? actual,
  int diasMinimos = 0,
}) {
  final minima = primeraFechaEntrega(diasMinimos);
  bool mismoDia(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
  final conservar = actual != null && actual.isBefore(minima) ? actual : null;
  final ultima = DateTime(minima.year + 1, minima.month, minima.day);
  return showDatePicker(
    context: context,
    initialDate: actual != null && (conservar != null || !actual.isAfter(ultima))
        ? actual
        : DateTime(minima.year, minima.month, minima.day + (diasMinimos == 0 ? 3 : 0)),
    firstDate: conservar ?? minima,
    lastDate: ultima,
    selectableDayPredicate: (dia) => !dia.isBefore(minima) || (conservar != null && mismoDia(dia, conservar)),
    helpText: diasMinimos == 0 ? 'Fecha de entrega' : 'Entrega · ${textoAnticipacion(diasMinimos).toLowerCase()}',
  );
}

/// Campo para elegir (o quitar) una fecha de entrega. Los días antes de
/// hoy + [diasMinimos] (la anticipación del taller) no se pueden elegir.
class SelectorFecha extends StatelessWidget {
  final DateTime? fecha;
  final ValueChanged<DateTime?> onCambio;
  final int diasMinimos;
  final String etiqueta;

  const SelectorFecha({
    super.key,
    required this.fecha,
    required this.onCambio,
    this.diasMinimos = 0,
    this.etiqueta = 'Fecha de entrega',
  });

  Future<void> _elegir(BuildContext context) async {
    final elegida = await elegirFechaEntrega(context, actual: fecha, diasMinimos: diasMinimos);
    if (elegida != null) onCambio(elegida);
  }

  @override
  Widget build(BuildContext context) {
    final actual = fecha;
    final minima = primeraFechaEntrega(diasMinimos);
    // Una fecha que ya tenía el pedido y quedó antes del mínimo se conserva,
    // pero se avisa
    final antesDelMinimo = actual != null && actual.isBefore(minima) && diasMinimos > 0;
    return InkWell(
      onTap: () => _elegir(context),
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: decoracionCampo(etiqueta, Icons.event_outlined)
            .copyWith(
          helperText: diasMinimos == 0
              ? null
              : antesDelMinimo
                  ? 'Esta fecha es antes de la anticipación mínima ($diasMinimos días)'
                  : '${textoAnticipacion(diasMinimos)}: desde el ${fechaCorta(minima)}',
          helperStyle: TextStyle(color: antesDelMinimo ? AppColors.warning : AppColors.goldDark),
          suffixIcon: actual == null
              ? null
              : IconButton(
                  tooltip: 'Quitar fecha',
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: () => onCambio(null),
                ),
        ),
        child: Text(
          actual == null ? 'Sin fecha' : fechaLarga(actual),
          style: TextStyle(
            color: actual == null ? AppColors.textoGris : AppColors.textoOscuro,
          ),
        ),
      ),
    );
  }
}

class BotonGuardar extends StatelessWidget {
  final String texto;
  final bool guardando;
  final VoidCallback onPressed;

  const BotonGuardar({
    super.key,
    required this.texto,
    required this.guardando,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: guardando ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.verde,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: guardando
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2.5,
              ),
            )
          : Text(
              texto,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
    );
  }
}
