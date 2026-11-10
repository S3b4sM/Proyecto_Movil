import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import '../../core/periodo_pedidos.dart';

/// Campo para buscar por nombre dentro de una lista, con botón para
/// borrar lo escrito.
class CampoBusqueda extends StatefulWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;

  const CampoBusqueda({
    super.key,
    required this.hint,
    required this.onChanged,
    this.controller,
  });

  @override
  State<CampoBusqueda> createState() => _CampoBusquedaState();
}

class _CampoBusquedaState extends State<CampoBusqueda> {
  late final TextEditingController _texto = widget.controller ?? TextEditingController();

  @override
  void dispose() {
    if (widget.controller == null) _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _texto,
      builder: (context, valor, _) => TextField(
        controller: _texto,
        onChanged: widget.onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: widget.hint,
          hintStyle: const TextStyle(color: AppColors.textoGris),
          prefixIcon: const Icon(Icons.search, color: AppColors.textoGris),
          suffixIcon: valor.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Borrar búsqueda',
                  icon: const Icon(Icons.close_rounded, color: AppColors.textoGris),
                  onPressed: () {
                    _texto.clear();
                    widget.onChanged('');
                  },
                ),
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.borde),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.borde),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.verde, width: 1.4),
          ),
        ),
      ),
    );
  }
}

/// Botón con el periodo de los pedidos ("Últimos 2 meses") que abre las
/// opciones de fecha, incluido un rango elegido en el calendario.
class SelectorPeriodo extends StatelessWidget {
  final PeriodoPedidos periodo;
  final ValueChanged<PeriodoPedidos> onCambio;

  const SelectorPeriodo({super.key, required this.periodo, required this.onCambio});

  Future<void> _elegir(BuildContext context) async {
    final tipo = await showModalBottomSheet<TipoPeriodo>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Text(
                  'Pedidos creados en',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textoOscuro),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  'Los pedidos sin entregar siempre aparecen en "Últimos 2 meses".',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textoGris),
                ),
              ),
              for (final t in TipoPeriodo.values)
                ListTile(
                  leading: Icon(
                    t == TipoPeriodo.rango ? Icons.date_range_rounded : Icons.event_note_outlined,
                    color: AppColors.verde,
                  ),
                  title: Text(t.etiqueta),
                  trailing: t == periodo.tipo ? const Icon(Icons.check_rounded, color: AppColors.verde) : null,
                  onTap: () => Navigator.pop(ctx, t),
                ),
            ],
          ),
        ),
      ),
    );
    if (tipo == null || !context.mounted) return;
    if (tipo != TipoPeriodo.rango) {
      onCambio(PeriodoPedidos(tipo));
      return;
    }
    final hoy = DateTime.now();
    final rango = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(hoy.year + 1, 12, 31),
      initialDateRange: periodo.rango ??
          DateTimeRange(start: DateTime(hoy.year, hoy.month - 1, hoy.day), end: hoy),
      helpText: 'Pedidos creados entre',
      saveText: 'Aplicar',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(primary: AppColors.verde),
        ),
        child: child!,
      ),
    );
    if (rango != null) onCambio(PeriodoPedidos.rango(rango));
  }

  @override
  Widget build(BuildContext context) {
    final filtrando = periodo.tipo != TipoPeriodo.dosMeses;
    return Material(
      color: filtrando ? AppColors.verde : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _elegir(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: filtrando ? AppColors.verde : AppColors.borde),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.calendar_month_outlined, size: 18, color: filtrando ? Colors.white : AppColors.verde),
              const SizedBox(width: 6),
              Text(
                periodo.etiquetaCorta(),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: filtrando ? Colors.white : AppColors.textoOscuro,
                ),
              ),
              Icon(Icons.expand_more_rounded, size: 18, color: filtrando ? Colors.white : AppColors.textoGris),
            ],
          ),
        ),
      ),
    );
  }
}
