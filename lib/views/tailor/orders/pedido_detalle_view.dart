import 'package:flutter/material.dart';
import '../../../controllers/pedido_detalle_controller.dart';
import '../../../core/app_colors.dart';
import '../../../core/formatos.dart';
import '../../../models/pago.dart';
import '../../../models/pedido.dart';
import '../../../models/usuario.dart';
import '../../../shared/widgets/estado_pedido_chip.dart';
import '../../../shared/widgets/resenas_widgets.dart';
import '../../../core/app_error.dart';
import '../../../services/recepcion_service.dart';
import '../../recepcion/selector_sastre.dart';
import 'editar_pedido_sheet.dart';
import 'registrar_pago_sheet.dart';

/// Detalle de un pedido: estado, datos, pagos y acciones.
class PedidoDetalleView extends StatefulWidget {
  final Pedido pedido;
  final AppRole rol;
  final ValueChanged<Pedido>? onCambio;
  final ValueChanged<String>? onEliminado;
  final void Function(String clienteId)? onEscribirCliente;

  /// Solo para pruebas y vistas previas.
  final PedidoDetalleController? controller;

  const PedidoDetalleView({
    super.key,
    required this.pedido,
    required this.rol,
    this.onCambio,
    this.onEliminado,
    this.onEscribirCliente,
    this.controller,
  });

  @override
  State<PedidoDetalleView> createState() => _PedidoDetalleViewState();
}

class _PedidoDetalleViewState extends State<PedidoDetalleView> {
  late final PedidoDetalleController _controller;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ??
        PedidoDetalleController(pedido: widget.pedido, rol: widget.rol);
    _controller.cargarPagos();
  }

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  /// Al marcar el pedido como entregado se abre la hoja para calificar al
  /// cliente.
  bool _pedirCalificacion = false;
  late EstadoPedido _estadoAnterior = widget.pedido.estado;

  void _resultado(String? error, String exito) {
    if (!mounted) return;
    if (error == null) widget.onCambio?.call(_controller.pedido);
    final estado = _controller.pedido.estado;
    if (error == null && estado == EstadoPedido.entregado && _estadoAnterior != EstadoPedido.entregado) {
      setState(() => _pedirCalificacion = true);
    }
    _estadoAnterior = estado;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? exito),
        backgroundColor: error == null ? AppColors.verde : AppColors.error,
      ),
    );
  }

  Future<void> _avanzar() async {
    final siguiente = _controller.pedido.estado.siguiente!;
    final error = await _controller.avanzarEstado();
    _resultado(error, 'Pedido marcado como ${siguiente.valor}');
  }

  /// Cambia al estado tocado en la línea de progreso. Para regresar a un
  /// estado anterior (por ejemplo si se marcó Terminado por error) pide
  /// confirmación.
  Future<void> _irAEstado(EstadoPedido estado) async {
    final actual = _controller.pedido.estado;
    if (estado == actual) return;

    if (estado.index < actual.index) {
      final confirmar = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Regresar el estado'),
          content: Text(
            'El pedido pasará de "${actual.valor}" a "${estado.valor}". '
            'El cliente verá el cambio en su app.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.verde),
              child: Text('Regresar a ${estado.valor}'),
            ),
          ],
        ),
      );
      if (confirmar != true) return;
    }

    final error = await _controller.cambiarEstado(estado);
    _resultado(error, 'Pedido marcado como ${estado.valor}');
  }

  Future<void> _elegirEstado() async {
    final estado = await showModalBottomSheet<EstadoPedido>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Cambiar estado',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            for (final e in EstadoPedido.values)
              ListTile(
                leading: Icon(Icons.circle, size: 12, color: colorEstado(e)),
                title: Text(e.valor),
                trailing: e == _controller.pedido.estado
                    ? const Icon(Icons.check, color: AppColors.verde)
                    : null,
                onTap: () => Navigator.pop(ctx, e),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (estado == null || estado == _controller.pedido.estado) return;
    final error = await _controller.cambiarEstado(estado);
    _resultado(error, 'Estado actualizado');
  }

  Future<void> _editar() async {
    final guardado = await mostrarEditarPedido(context, _controller);
    if (guardado == true) _resultado(null, 'Pedido actualizado');
  }

  Future<void> _registrarPago() async {
    final guardado = await mostrarRegistrarPago(context, _controller);
    if (guardado == true) _resultado(null, 'Pago registrado');
  }

  Future<void> _eliminar() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar pedido'),
        content: const Text(
          'Se borrarán también sus pagos. Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;

    final error = await _controller.eliminar();
    if (!mounted) return;
    if (error == null) {
      widget.onEliminado?.call(_controller.pedido.id);
      Navigator.of(context).pop();
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? 'Pedido eliminado'),
        backgroundColor: error == null ? AppColors.verde : AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final pedido = _controller.pedido;
        return Scaffold(
          backgroundColor: AppColors.fondo,
          appBar: AppBar(
            backgroundColor: AppColors.fondo,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            foregroundColor: AppColors.textoOscuro,
            title: const Text(
              'Detalle del pedido',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            actions: [
              PopupMenuButton<String>(
                onSelected: (opcion) {
                  switch (opcion) {
                    case 'editar':
                      _editar();
                    case 'estado':
                      _elegirEstado();
                    case 'eliminar':
                      _eliminar();
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'editar', child: Text('Editar pedido')),
                  const PopupMenuItem(value: 'estado', child: Text('Cambiar estado')),
                  if (_controller.puedeEliminar)
                    const PopupMenuItem(
                      value: 'eliminar',
                      child: Text(
                        'Eliminar pedido',
                        style: TextStyle(color: AppColors.error),
                      ),
                    ),
                ],
              ),
            ],
          ),
          body: Stack(
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                    children: [
                      _TarjetaEncargo(pedido: pedido),
                      const SizedBox(height: 12),
                      _TarjetaCliente(
                        pedido: pedido,
                        onEscribir: widget.onEscribirCliente == null
                            ? null
                            : () => widget.onEscribirCliente!(pedido.clienteId),
                      ),
                      const SizedBox(height: 12),
                      _TarjetaSastre(pedido: pedido, puedeAsignar: _controller.puedeVerFinanzas),
                      const SizedBox(height: 12),
                      _TarjetaEstado(
                        estado: pedido.estado,
                        onAvanzar: _controller.procesando ? null : _avanzar,
                        onElegir: _controller.procesando ? null : _irAEstado,
                      ),
                      const SizedBox(height: 12),
                      _TarjetaDatos(pedido: pedido, onEditar: _editar),
                      if (pedido.estado == EstadoPedido.entregado) ...[
                        const SizedBox(height: 12),
                        _Tarjeta(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const _Titulo('Calificaciones'),
                              const SizedBox(height: 10),
                              ResenasDelPedido(
                                key: ValueKey('resenas-${pedido.id}-$_pedirCalificacion'),
                                pedidoId: pedido.id,
                                soyTaller: true,
                                nombreOtro: pedido.clienteNombre ?? 'el cliente',
                                pedirAlCargar: _pedirCalificacion,
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (_controller.puedeVerFinanzas) ...[
                        const SizedBox(height: 12),
                        _TarjetaPagos(
                          controller: _controller,
                          onRegistrar: _registrarPago,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (_controller.procesando)
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: LinearProgressIndicator(
                    color: AppColors.verde,
                    backgroundColor: AppColors.verdeSuave,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Tarjeta extends StatelessWidget {
  final Widget child;

  const _Tarjeta({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borde),
      ),
      child: child,
    );
  }
}

class _Titulo extends StatelessWidget {
  final String texto;
  final Widget? accion;

  const _Titulo(this.texto, {this.accion});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            texto,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.textoOscuro,
            ),
          ),
        ),
        ?accion,
      ],
    );
  }
}

/// Lo que le mandaron a hacer al taller, bien visible arriba del todo.
class _TarjetaEncargo extends StatelessWidget {
  final Pedido pedido;

  const _TarjetaEncargo({required this.pedido});

  @override
  Widget build(BuildContext context) {
    final fecha = pedido.fechaEntrega;
    final dias = pedido.activo ? pedido.diasParaEntrega(DateTime.now()) : null;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryGreen, AppColors.accentGreen],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.content_cut, size: 16, color: AppColors.gold),
              SizedBox(width: 6),
              Text(
                'LO QUE TE ENCARGARON',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.3,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            pedido.encargo,
            style: const TextStyle(
              fontSize: 24,
              height: 1.2,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          if (pedido.tieneDetalleEncargo) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                pedido.observaciones!.trim(),
                style: const TextStyle(color: Colors.white, height: 1.4),
              ),
            ),
          ],
          if (fecha != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.event_outlined, size: 16, color: Colors.white70),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Entrega: ${fechaLarga(fecha)}${dias == null ? '' : ' · ${textoEntrega(dias)}'}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Quién hace el trabajo: recepción y el admin lo eligen; el sastre lo ve.
class _TarjetaSastre extends StatefulWidget {
  final Pedido pedido;
  final bool puedeAsignar;

  const _TarjetaSastre({required this.pedido, required this.puedeAsignar});

  @override
  State<_TarjetaSastre> createState() => _TarjetaSastreState();
}

class _TarjetaSastreState extends State<_TarjetaSastre> {
  late String? _asignado = widget.pedido.sastreId;
  bool _guardando = false;

  Future<void> _asignar(String? usuarioId) async {
    final anterior = _asignado;
    setState(() {
      _asignado = usuarioId;
      _guardando = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await RecepcionService().asignarSastre(widget.pedido.id, usuarioId);
      messenger.showSnackBar(SnackBar(
        content: Text(usuarioId == null ? 'Pedido sin asignar' : 'Trabajo asignado. Le llegó la notificación.'),
      ));
    } catch (e) {
      if (mounted) setState(() => _asignado = anterior);
      messenger.showSnackBar(SnackBar(content: Text(mensajeDeError(e)), backgroundColor: AppColors.error));
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Titulo('Quién lo hace', accion: _guardando
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : null),
          const SizedBox(height: 10),
          if (widget.puedeAsignar)
            SelectorSastre(tallerId: widget.pedido.tallerId, valor: _asignado, onCambio: _guardando ? null : _asignar)
          else
            Row(children: [
              const Icon(Icons.content_cut_rounded, size: 18, color: AppColors.salvia),
              const SizedBox(width: 8),
              NombreSastre(tallerId: widget.pedido.tallerId, usuarioId: _asignado),
            ]),
        ],
      ),
    );
  }
}

class _TarjetaCliente extends StatelessWidget {
  final Pedido pedido;
  final VoidCallback? onEscribir;

  const _TarjetaCliente({required this.pedido, this.onEscribir});

  @override
  Widget build(BuildContext context) {
    final nombre = pedido.clienteNombre ?? 'Cliente sin nombre';
    final iniciales = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    return _Tarjeta(
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: AppColors.verdeSuave,
            child: Text(
              iniciales,
              style: const TextStyle(
                color: AppColors.verde,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textoOscuro,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Creado el ${fechaCorta(pedido.createdAt.toLocal())}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textoGris),
                ),
              ],
            ),
          ),
          if (onEscribir != null)
            IconButton.filledTonal(
              tooltip: 'Escribir al cliente',
              onPressed: onEscribir,
              style: IconButton.styleFrom(
                backgroundColor: AppColors.verdeSuave,
                foregroundColor: AppColors.verde,
              ),
              icon: const Icon(Icons.chat_bubble_outline),
            ),
        ],
      ),
    );
  }
}

/// Progreso del pedido en 4 pasos y botón para avanzar al siguiente.
/// Tocar un paso lleva el pedido a ese estado (también hacia atrás).
class _TarjetaEstado extends StatelessWidget {
  final EstadoPedido estado;
  final VoidCallback? onAvanzar;
  final ValueChanged<EstadoPedido>? onElegir;

  const _TarjetaEstado({
    required this.estado,
    required this.onAvanzar,
    this.onElegir,
  });

  @override
  Widget build(BuildContext context) {
    final siguiente = estado.siguiente;

    Widget tocable(EstadoPedido paso, Widget child) {
      final activo = onElegir != null && paso != estado;
      final boton = InkWell(
        customBorder: const CircleBorder(),
        mouseCursor: activo ? SystemMouseCursors.click : MouseCursor.defer,
        onTap: activo ? () => onElegir!(paso) : null,
        child: Padding(padding: const EdgeInsets.all(6), child: child),
      );
      return activo
          ? Tooltip(message: 'Cambiar a ${paso.valor}', child: boton)
          : boton;
    }

    return _Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Titulo('Estado', accion: EstadoPedidoChip(estado: estado)),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final paso in EstadoPedido.values) ...[
                if (paso.index > 0)
                  Expanded(
                    child: Container(
                      height: 3,
                      color: paso.index <= estado.index
                          ? AppColors.verde
                          : AppColors.borde,
                    ),
                  ),
                tocable(
                  paso,
                  _Paso(
                    completado: paso.index <= estado.index,
                    actual: paso == estado,
                  ),
                ),
              ],
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final paso in EstadoPedido.values)
                MouseRegion(
                  cursor: onElegir != null && paso != estado
                      ? SystemMouseCursors.click
                      : MouseCursor.defer,
                  child: GestureDetector(
                    onTap: onElegir != null && paso != estado
                        ? () => onElegir!(paso)
                        : null,
                    child: Text(
                      paso.valor,
                      style: TextStyle(
                        fontSize: 11,
                        color: paso == estado
                            ? AppColors.verde
                            : AppColors.textoGris,
                        fontWeight:
                            paso == estado ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (onElegir != null) ...[
            const SizedBox(height: 8),
            const Text(
              'Toca un paso para cambiar el estado, incluso para regresar a uno anterior.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: AppColors.textoGris),
            ),
          ],
          if (siguiente != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAvanzar,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.verde,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.arrow_forward_rounded, size: 20),
              label: Text('Marcar como ${siguiente.valor}'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Paso extends StatelessWidget {
  final bool completado;

  /// El estado en el que está el pedido: se resalta con un aro dorado.
  final bool actual;

  const _Paso({required this.completado, this.actual = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: completado ? AppColors.verde : Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: completado ? AppColors.verde : AppColors.borde,
          width: 2,
        ),
        boxShadow: actual
            ? const [BoxShadow(color: AppColors.gold, spreadRadius: 3)]
            : null,
      ),
      child: completado
          ? const Icon(Icons.check, size: 14, color: Colors.white)
          : null,
    );
  }
}

class _TarjetaDatos extends StatelessWidget {
  final Pedido pedido;
  final VoidCallback onEditar;

  const _TarjetaDatos({required this.pedido, required this.onEditar});

  @override
  Widget build(BuildContext context) {
    final fecha = pedido.fechaEntrega;
    String textoFecha = 'Sin fecha';
    if (fecha != null) {
      textoFecha = fechaLarga(fecha);
      if (pedido.activo) {
        textoFecha += ' · ${textoEntrega(pedido.diasParaEntrega(DateTime.now())!)}';
      }
    }

    return _Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Titulo(
            'Detalles',
            accion: TextButton(
              onPressed: onEditar,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.verde,
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 32),
              ),
              child: const Text('Editar'),
            ),
          ),
          const SizedBox(height: 8),
          _Dato(icono: Icons.event_outlined, etiqueta: 'Entrega', valor: textoFecha),
          _Dato(
            icono: Icons.payments_outlined,
            etiqueta: 'Precio',
            valor: moneda(pedido.precioTotal),
          ),
          _Dato(
            icono: Icons.notes,
            etiqueta: 'Notas',
            valor: pedido.observaciones ?? 'Sin notas',
          ),
        ],
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  final IconData icono;
  final String etiqueta;
  final String valor;

  const _Dato({required this.icono, required this.etiqueta, required this.valor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 18, color: AppColors.textoGris),
          const SizedBox(width: 10),
          SizedBox(
            width: 64,
            child: Text(
              etiqueta,
              style: const TextStyle(color: AppColors.textoGris, fontSize: 14),
            ),
          ),
          Expanded(
            child: Text(
              valor,
              style: const TextStyle(color: AppColors.textoOscuro, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaPagos extends StatelessWidget {
  final PedidoDetalleController controller;
  final VoidCallback onRegistrar;

  const _TarjetaPagos({required this.controller, required this.onRegistrar});

  @override
  Widget build(BuildContext context) {
    final saldo = controller.saldo;

    return _Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Titulo('Pagos'),
          const SizedBox(height: 12),
          if (controller.cargandoPagos)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.verde),
              ),
            )
          else if (controller.errorPagos != null)
            Text(
              controller.errorPagos!,
              style: const TextStyle(color: AppColors.error),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: _Cifra(
                    etiqueta: 'Pagado',
                    valor: moneda(controller.totalPagado),
                  ),
                ),
                Expanded(
                  child: _Cifra(
                    etiqueta: 'Saldo',
                    valor: moneda(saldo),
                    color: saldo > 0 ? const Color(0xFFA8762A) : AppColors.verde,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: controller.progresoPago,
                minHeight: 6,
                color: AppColors.verde,
                backgroundColor: AppColors.verdeSuave,
              ),
            ),
            if (controller.pagos.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final pago in controller.pagos) _FilaPago(pago: pago),
            ],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: controller.procesando ? null : onRegistrar,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.verde,
                side: const BorderSide(color: AppColors.verde),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Registrar pago'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Cifra extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final Color color;

  const _Cifra({
    required this.etiqueta,
    required this.valor,
    this.color = AppColors.textoOscuro,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          etiqueta,
          style: const TextStyle(fontSize: 12, color: AppColors.textoGris),
        ),
        const SizedBox(height: 2),
        Text(
          valor,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _FilaPago extends StatelessWidget {
  final Pago pago;

  const _FilaPago({required this.pago});

  @override
  Widget build(BuildContext context) {
    final fecha = pago.createdAt.toLocal();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          const Icon(Icons.check_circle, size: 18, color: AppColors.verde),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${pago.tipo.etiqueta} · ${pago.metodo.etiqueta}',
              style: const TextStyle(fontSize: 14, color: AppColors.textoOscuro),
            ),
          ),
          Text(
            '${fechaCorta(fecha)}  ',
            style: const TextStyle(fontSize: 12, color: AppColors.textoGris),
          ),
          Text(
            moneda(pago.monto),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
