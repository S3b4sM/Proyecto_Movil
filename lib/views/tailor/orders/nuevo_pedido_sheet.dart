import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../controllers/nuevo_pedido_controller.dart';
import '../../../core/app_colors.dart';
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

  /// Valor elegido en "Prenda o servicio": el id de una prenda del
  /// catálogo, [_comun] + nombre de una prenda común, o null.
  String? _prenda;
  DateTime? _fechaEntrega;

  static const String _comun = 'comun:';
  static const String _agregar = '__agregar__';

  /// Para volver a dibujar el selector con la prenda recién agregada.
  int _versionSelector = 0;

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

  void _elegirPrenda(String? valor) {
    if (valor == _agregar) {
      _agregarPrenda();
      return;
    }
    setState(() => _prenda = valor);
    final precio = _controller.precioDe(valor);
    if (precio > 0) _precioCtrl.text = precio.round().toString();
  }

  /// Agrega al catálogo una prenda o servicio con su precio y lo elige.
  Future<void> _agregarPrenda() async {
    final anterior = _prenda;
    // El selector no se queda en "Agregar..."
    setState(() => _versionSelector++);
    final datos = await showDialog<(String, double)>(
      context: context,
      builder: (_) => _DialogoPrendaPedido(nombresUsados: _controller.nombresUsados),
    );
    if (datos == null || !mounted) {
      setState(() => _prenda = anterior);
      return;
    }
    final (nombre, precio) = datos;
    final error = await _controller.agregarPrenda(nombre, precio);
    if (!mounted) return;
    if (error != null) {
      setState(() => _prenda = anterior);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: AppColors.error),
      );
      return;
    }
    setState(() {
      _prenda = _controller.agregada!.id;
      _versionSelector++;
    });
    if (precio > 0) _precioCtrl.text = precio.round().toString();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;

    final error = await _controller.crear(
      clienteId: _clienteId!,
      prendaId: _prenda != null && !_prenda!.startsWith(_comun) ? _prenda : null,
      prendaComun: _prenda != null && _prenda!.startsWith(_comun) ? _prenda!.substring(_comun.length) : null,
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
          // Solo el nombre: el precio va en su propio campo
          DropdownButtonFormField<String?>(
            key: ValueKey('prenda-$_versionSelector'),
            initialValue: _prenda,
            isExpanded: true,
            menuMaxHeight: 420,
            decoration: decoracionCampo(
              'Prenda o servicio',
              Icons.checkroom_outlined,
            ),
            items: [
              for (final p in _controller.prendas)
                DropdownMenuItem<String?>(value: p.id, child: Text(p.nombre)),
              for (final n in _controller.comunesDisponibles)
                DropdownMenuItem<String?>(value: '$_comun$n', child: Text(n)),
              const DropdownMenuItem<String?>(
                value: _agregar,
                child: Row(
                  children: [
                    Icon(Icons.add_circle_outline_rounded, color: AppColors.verde, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Agregar prenda o servicio',
                      style: TextStyle(color: AppColors.verde, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
            onChanged: _controller.guardando ? null : _elegirPrenda,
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

/// Pide el nombre y el precio de una prenda o servicio nuevo.
class _DialogoPrendaPedido extends StatefulWidget {
  /// Nombres en minúscula que ya están en la lista.
  final Set<String> nombresUsados;

  const _DialogoPrendaPedido({required this.nombresUsados});

  @override
  State<_DialogoPrendaPedido> createState() => _DialogoPrendaPedidoState();
}

class _DialogoPrendaPedidoState extends State<_DialogoPrendaPedido> {
  final _formulario = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _precio = TextEditingController();

  @override
  void dispose() {
    _nombre.dispose();
    _precio.dispose();
    super.dispose();
  }

  void _aceptar() {
    if (!_formulario.currentState!.validate()) return;
    final nombre = _nombre.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    Navigator.pop(context, (nombre, parsearPrecio(_precio.text)));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Agregar prenda o servicio'),
      content: Form(
        key: _formulario,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nombre,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'Nombre',
                hintText: 'Ej: Guayabera, cambio de cremallera',
              ),
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return 'Escribe el nombre';
                if (widget.nombresUsados.contains(t.toLowerCase())) return 'Ya está en la lista';
                return null;
              },
            ),
            TextFormField(
              controller: _precio,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Precio (opcional)',
                prefixText: r'$ ',
              ),
              onFieldSubmitted: (_) => _aceptar(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: _aceptar,
          style: FilledButton.styleFrom(backgroundColor: AppColors.verde),
          child: const Text('Agregar'),
        ),
      ],
    );
  }
}
