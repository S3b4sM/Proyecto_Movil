import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import '../../core/app_error.dart';
import '../../core/app_tema.dart';
import '../../core/formatos.dart';
import '../../models/pago.dart';
import '../../models/recepcion.dart';
import '../../services/recepcion_service.dart';
import '../../shared/widgets/marca.dart';

/// Caja del día: lo cobrado por medio de pago, la lista de cobros y el
/// cierre diario (que el admin ve en Finanzas).
class CajaView extends StatefulWidget {
  final String tallerId;

  const CajaView({super.key, required this.tallerId});

  @override
  State<CajaView> createState() => _CajaViewState();
}

class _CajaViewState extends State<CajaView> {
  final _servicio = RecepcionService();
  DateTime _dia = DateTime.now();
  late Future<List<CobroDelDia>> _cobros = _servicio.cobrosDelDia(widget.tallerId, _dia);
  late Future<List<CierreCaja>> _cierres = _cierresSeguros();
  bool _cerrando = false;

  Future<List<CierreCaja>> _cierresSeguros() =>
      _servicio.cierresRecientes(widget.tallerId).catchError((_) => <CierreCaja>[]);

  bool get _esHoy {
    final hoy = DateTime.now();
    return _dia.year == hoy.year && _dia.month == hoy.month && _dia.day == hoy.day;
  }

  void _cambiarDia(int delta) {
    final nuevo = DateTime(_dia.year, _dia.month, _dia.day + delta);
    if (nuevo.isAfter(DateTime.now())) return;
    setState(() {
      _dia = nuevo;
      _cobros = _servicio.cobrosDelDia(widget.tallerId, _dia);
    });
  }

  Future<void> _cerrar(TotalesCaja totales) async {
    final notas = TextEditingController();
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cerrar la caja'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Total del día: ${moneda(totales.total)} en ${totales.cobros} '
                '${totales.cobros == 1 ? 'cobro' : 'cobros'}.'),
            const SizedBox(height: 12),
            TextField(
              controller: notas,
              maxLength: 300,
              decoration: const InputDecoration(hintText: 'Notas (opcional): diferencias, gastos...'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Cerrar caja')),
        ],
      ),
    );
    final texto = notas.text;
    notas.dispose();
    if (confirmar != true || !mounted) return;
    setState(() => _cerrando = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _servicio.cerrarCaja(widget.tallerId, _dia, totales, notas: texto);
      messenger.showSnackBar(const SnackBar(content: Text('Caja cerrada. El administrador ya puede verla.')));
      if (mounted) {
        setState(() {
          _cierres = _cierresSeguros();
        });
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(mensajeDeError(e)), backgroundColor: AppColors.error));
    } finally {
      if (mounted) setState(() => _cerrando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Caja del día')),
      body: FutureBuilder<List<CobroDelDia>>(
        future: _cobros,
        builder: (context, snapshot) {
          final cobros = snapshot.data ?? const <CobroDelDia>[];
          final totales = TotalesCaja.de(cobros);
          return RefreshIndicator(
            onRefresh: () async {
              setState(() {
                _cobros = _servicio.cobrosDelDia(widget.tallerId, _dia);
                _cierres = _cierresSeguros();
              });
              await _cobros;
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: [
                Row(
                  children: [
                    IconButton(onPressed: () => _cambiarDia(-1), icon: const Icon(Icons.chevron_left_rounded)),
                    Expanded(
                      child: Text(
                        (_esHoy ? 'Hoy · ${fechaLarga(_dia)}' : fechaLarga(_dia)).toUpperCase(),
                        textAlign: TextAlign.center,
                        style: AppTextos.etiqueta,
                      ),
                    ),
                    IconButton(
                      onPressed: _esHoy ? null : () => _cambiarDia(1),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: AppColors.musgo, borderRadius: BorderRadius.circular(18)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('TOTAL COBRADO', style: AppTextos.etiquetaSuave.copyWith(color: AppColors.eucalipto)),
                      const SizedBox(height: 6),
                      Text(
                        snapshot.connectionState == ConnectionState.done ? moneda(totales.total) : '—',
                        style: AppTextos.titulo.copyWith(color: AppColors.marfil, fontSize: 40),
                      ),
                      Text('${totales.cobros} ${totales.cobros == 1 ? 'cobro' : 'cobros'}',
                          style: const TextStyle(color: AppColors.eucalipto)),
                      const SizedBox(height: 16),
                      for (final m in MetodoPago.values)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              Icon(_iconoMetodo(m), size: 17, color: AppColors.eucalipto),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(m.etiqueta.toUpperCase(),
                                    style: AppTextos.etiquetaSuave.copyWith(color: AppColors.marfil)),
                              ),
                              Text(moneda(totales.de(m)),
                                  style: const TextStyle(color: AppColors.marfil, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _cerrando || snapshot.connectionState != ConnectionState.done ? null : () => _cerrar(totales),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  icon: const Icon(Icons.lock_outline_rounded),
                  label: Text(_esHoy ? 'CERRAR CAJA DE HOY' : 'GUARDAR CIERRE DE ESTE DÍA',
                      style: const TextStyle(letterSpacing: 1.4)),
                ),
                const SizedBox(height: 26),
                const TituloSeccion('Cobros del día'),
                const SizedBox(height: 10),
                if (snapshot.hasError)
                  Text(mensajeDeError(snapshot.error!), style: const TextStyle(color: AppColors.danger))
                else if (snapshot.connectionState != ConnectionState.done)
                  const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
                else if (cobros.isEmpty)
                  const Text('Aún no hay cobros este día.', style: TextStyle(color: AppColors.textGrey))
                else
                  for (final c in cobros)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.lino),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: AppColors.lino,
                            child: Icon(_iconoMetodo(c.metodo), size: 17, color: AppColors.musgo),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(c.encargo,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text(
                                  '${c.cliente} · ${c.tipo.etiqueta} · '
                                  '${c.hora.hour}:${c.hora.minute.toString().padLeft(2, '0')}',
                                  style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
                                ),
                              ],
                            ),
                          ),
                          Text(moneda(c.monto), style: const TextStyle(fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                const SizedBox(height: 22),
                const TituloSeccion('Cierres anteriores'),
                const SizedBox(height: 10),
                FutureBuilder<List<CierreCaja>>(
                  future: _cierres,
                  builder: (context, s) {
                    final cierres = s.data ?? const <CierreCaja>[];
                    if (cierres.isEmpty) {
                      return const Text('Todavía no hay cierres guardados.', style: TextStyle(color: AppColors.textGrey));
                    }
                    return Column(
                      children: [
                        for (final c in cierres)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.lock_rounded, color: AppColors.salvia),
                            title: Text(fechaLarga(c.fecha)),
                            subtitle: Text('${c.cobros} cobros${c.notas == null ? '' : ' · ${c.notas}'}'),
                            trailing: Text(moneda(c.total), style: const TextStyle(fontWeight: FontWeight.w600)),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  static IconData _iconoMetodo(MetodoPago m) => switch (m) {
        MetodoPago.efectivo => Icons.payments_outlined,
        MetodoPago.transferencia => Icons.swap_horiz_rounded,
        MetodoPago.tarjeta => Icons.credit_card_rounded,
        MetodoPago.otro => Icons.more_horiz_rounded,
      };
}
