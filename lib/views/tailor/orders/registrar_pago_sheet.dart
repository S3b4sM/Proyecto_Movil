import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../controllers/pedido_detalle_controller.dart';
import '../../../core/app_colors.dart';
import '../../../core/formatos.dart';
import '../../../models/pago.dart';
import '../../../shared/widgets/formulario_widgets.dart';

/// Abre el formulario de pago. Devuelve true si se registró.
Future<bool?> mostrarRegistrarPago(
  BuildContext context,
  PedidoDetalleController controller,
) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => RegistrarPagoSheet(controller: controller),
  );
}

class RegistrarPagoSheet extends StatefulWidget {
  final PedidoDetalleController controller;

  const RegistrarPagoSheet({super.key, required this.controller});

  @override
  State<RegistrarPagoSheet> createState() => _RegistrarPagoSheetState();
}

class _RegistrarPagoSheetState extends State<RegistrarPagoSheet> {
  final _formKey = GlobalKey<FormState>();
  final _montoCtrl = TextEditingController();
  TipoPago _tipo = TipoPago.abono;
  MetodoPago _metodo = MetodoPago.efectivo;

  @override
  void dispose() {
    _montoCtrl.dispose();
    super.dispose();
  }

  /// "Pago final" rellena el monto con el saldo pendiente.
  void _cambiarTipo(TipoPago tipo) {
    setState(() => _tipo = tipo);
    final saldo = widget.controller.saldo;
    if (tipo == TipoPago.pagoFinal && saldo > 0) {
      _montoCtrl.text = saldo.round().toString();
    }
  }

  String? _validarMonto(String? texto) {
    final monto = parsearPrecio(texto ?? '');
    if (monto <= 0) return 'Indica un monto mayor que 0';
    return null;
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    final error = await widget.controller.registrarPago(
      monto: parsearPrecio(_montoCtrl.text),
      tipo: _tipo,
      metodo: _metodo,
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return HojaInferior(
      titulo: 'Registrar pago',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Saldo pendiente: ${moneda(widget.controller.saldo)}',
              style: const TextStyle(color: AppColors.textoGris),
            ),
            const SizedBox(height: 14),
            SegmentedButton<TipoPago>(
              segments: [
                for (final t in TipoPago.values)
                  ButtonSegment(value: t, label: Text(t.etiqueta)),
              ],
              selected: {_tipo},
              onSelectionChanged: (s) => _cambiarTipo(s.first),
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: AppColors.verdeSuave,
                selectedForegroundColor: AppColors.verde,
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _montoCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: decoracionCampo('Monto', Icons.attach_money),
              validator: _validarMonto,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<MetodoPago>(
              initialValue: _metodo,
              decoration: decoracionCampo('Método', Icons.account_balance_wallet_outlined),
              items: [
                for (final m in MetodoPago.values)
                  DropdownMenuItem(value: m, child: Text(m.etiqueta)),
              ],
              onChanged: (m) => setState(() => _metodo = m ?? _metodo),
            ),
            const SizedBox(height: 24),
            ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) => BotonGuardar(
                texto: 'Registrar pago',
                guardando: widget.controller.procesando,
                onPressed: _guardar,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
