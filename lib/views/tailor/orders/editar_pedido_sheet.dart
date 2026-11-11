import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../controllers/pedido_detalle_controller.dart';
import '../../../core/app_colors.dart';
import '../../../services/taller_service.dart';
import '../../../shared/widgets/formulario_widgets.dart';

/// Abre el formulario de edición. Devuelve true si se guardó.
Future<bool?> mostrarEditarPedido(
  BuildContext context,
  PedidoDetalleController controller,
) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => EditarPedidoSheet(controller: controller),
  );
}

class EditarPedidoSheet extends StatefulWidget {
  final PedidoDetalleController controller;

  const EditarPedidoSheet({super.key, required this.controller});

  @override
  State<EditarPedidoSheet> createState() => _EditarPedidoSheetState();
}

class _EditarPedidoSheetState extends State<EditarPedidoSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _precioCtrl;
  late final TextEditingController _notasCtrl;
  DateTime? _fechaEntrega;

  /// Días mínimos de anticipación del taller (bloquean el calendario).
  int _diasAnticipacion = 0;

  @override
  void initState() {
    super.initState();
    final pedido = widget.controller.pedido;
    TallerService().diasAnticipacion(pedido.tallerId).then((dias) {
      if (mounted) setState(() => _diasAnticipacion = dias);
    });
    _precioCtrl =
        TextEditingController(text: pedido.precioTotal.round().toString());
    _notasCtrl = TextEditingController(text: pedido.observaciones ?? '');
    _fechaEntrega = pedido.fechaEntrega;
  }

  @override
  void dispose() {
    _precioCtrl.dispose();
    _notasCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    final error = await widget.controller.actualizar(
      precioTotal: parsearPrecio(_precioCtrl.text),
      fechaEntrega: _fechaEntrega,
      observaciones: _notasCtrl.text,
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
      titulo: 'Editar pedido',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _precioCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: decoracionCampo('Precio total', Icons.payments_outlined),
              validator: validarPrecio,
            ),
            const SizedBox(height: 14),
            SelectorFecha(
              fecha: _fechaEntrega,
              diasMinimos: _diasAnticipacion,
              onCambio: (fecha) => setState(() => _fechaEntrega = fecha),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _notasCtrl,
              maxLines: 3,
              decoration: decoracionCampo('Notas / detalle de ajustes', Icons.notes),
            ),
            const SizedBox(height: 24),
            ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) => BotonGuardar(
                texto: 'Guardar cambios',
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
