import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../controllers/nuevo_pedido_controller.dart';
import '../../../core/app_colors.dart';
import '../../../core/formatos.dart';
import '../../../models/pedido.dart';
import '../../../shared/widgets/formulario_widgets.dart';

/// Abre el formulario de nuevo pedido. Devuelve el pedido creado, o null
/// si se canceló.
Future<Pedido?> mostrarNuevoPedido(BuildContext context, String tallerId) {
  return showModalBottomSheet<Pedido>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => NuevoPedidoSheet(tallerId: tallerId),
  );
}

class NuevoPedidoSheet extends StatefulWidget {
  final String tallerId;

  /// Solo para pruebas y vistas previas.
  final NuevoPedidoController? controller;

  const NuevoPedidoSheet({super.key, required this.tallerId, this.controller});

  @override
  State<NuevoPedidoSheet> createState() => _NuevoPedidoSheetState();
}

class _NuevoPedidoSheetState extends State<NuevoPedidoSheet> {
  late final NuevoPedidoController _controller;
  final _formKey = GlobalKey<FormState>();
  final _precioCtrl = TextEditingController();
  final _notasCtrl = TextEditingController();

  String? _clienteId;
  String? _prendaId;
  DateTime? _fechaEntrega;

  @override
  void initState() {
    super.initState();
    _controller =
        widget.controller ?? NuevoPedidoController(tallerId: widget.tallerId);
    _controller.cargar();
  }

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    _precioCtrl.dispose();
    _notasCtrl.dispose();
    super.dispose();
  }

  void _elegirPrenda(String? prendaId) {
    setState(() => _prendaId = prendaId);
    final precio = _controller.precioDe(prendaId);
    if (precio > 0) _precioCtrl.text = precio.round().toString();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;

    final error = await _controller.crear(
      clienteId: _clienteId!,
      prendaId: _prendaId,
      precioTotal: parsearPrecio(_precioCtrl.text),
      fechaEntrega: _fechaEntrega,
      observaciones: _notasCtrl.text,
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(_controller.creado);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pedido creado'),
          backgroundColor: AppColors.verde,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return HojaInferior(
      titulo: 'Nuevo pedido',
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          if (_controller.cargando) {
            return const SizedBox(
              height: 200,
              child: Center(
                child: CircularProgressIndicator(color: AppColors.verde),
              ),
            );
          }
          if (_controller.errorCarga != null) {
            return MensajeHoja(
              icono: Icons.cloud_off,
              texto: _controller.errorCarga!,
              accion: 'Reintentar',
              onAccion: _controller.cargar,
            );
          }
          if (_controller.clientes.isEmpty) {
            return const MensajeHoja(
              icono: Icons.person_add_alt_1_outlined,
              texto: 'Primero registra un cliente en la pestaña Clientes '
                  'para poder crear su pedido.',
            );
          }
          return _buildFormulario();
        },
      ),
    );
  }

  Widget _buildFormulario() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _clienteId,
            isExpanded: true,
            decoration: decoracionCampo('Cliente', Icons.person_outline),
            items: [
              for (final c in _controller.clientes)
                DropdownMenuItem(value: c.id, child: Text(c.nombreCompleto)),
            ],
            onChanged: (valor) => setState(() => _clienteId = valor),
            validator: (valor) => valor == null ? 'Elige un cliente' : null,
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String?>(
            initialValue: _prendaId,
            isExpanded: true,
            decoration: decoracionCampo(
              'Prenda o servicio (opcional)',
              Icons.checkroom_outlined,
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Sin prenda del catálogo'),
              ),
              for (final p in _controller.prendas)
                DropdownMenuItem<String?>(
                  value: p.id,
                  child: Text('${p.nombre} · ${moneda(p.precioBase)}'),
                ),
            ],
            onChanged: _elegirPrenda,
          ),
          const SizedBox(height: 14),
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
            diasMinimos: _controller.diasAnticipacion,
            onCambio: (fecha) => setState(() => _fechaEntrega = fecha),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _notasCtrl,
            maxLines: 3,
            decoration: decoracionCampo('Notas / detalle de ajustes', Icons.notes),
          ),
          const SizedBox(height: 24),
          BotonGuardar(
            texto: 'Guardar pedido',
            guardando: _controller.guardando,
            onPressed: _guardar,
          ),
        ],
      ),
    );
  }
}
