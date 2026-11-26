import 'package:flutter/material.dart';
import '../../controllers/pedido_detalle_controller.dart';
import '../../core/app_colors.dart';
import '../../core/app_error.dart';
import '../../core/app_tema.dart';
import '../../core/formatos.dart';
import '../../models/pedido.dart';
import '../../models/recepcion.dart';
import '../../models/usuario.dart';
import '../../services/chat_service.dart';
import '../../services/pedido_service.dart';
import '../../services/recepcion_service.dart';
import '../tailor/orders/registrar_pago_sheet.dart';

/// Envía un mensaje por el chat del cliente del pedido (crea la
/// conversación si no existe).
Future<void> mensajeAlCliente(Pedido pedido, String texto) async {
  final chat = ChatService();
  final conversacion = await chat.obtenerOCrearConversacion(tallerId: pedido.tallerId, clienteId: pedido.clienteId);
  await chat.enviarMensaje(conversacionId: conversacion.id, tallerId: pedido.tallerId, contenido: texto);
}

/// "Tu prenda está lista" por el chat.
Future<void> avisarPrendaLista(BuildContext context, Pedido pedido) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await mensajeAlCliente(
      pedido,
      '✨ ¡Tu prenda está lista! ${pedido.encargo}. Puedes pasar a recogerla en nuestro horario de atención.',
    );
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: AppColors.musgo,
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text('Aviso enviado: ${pedido.clienteNombre ?? 'el cliente'} ya sabe que su prenda está lista.')),
          ],
        ),
      ),
    );
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(mensajeDeError(e)), backgroundColor: AppColors.error));
  }
}

/// Entrega de una prenda en el mostrador: saldo (con cobro), revisión con
/// el cliente y comprobante por el chat. Devuelve true si se entregó.
Future<bool?> mostrarEntregarPedido(BuildContext context, {required String pedidoId, required AppRole rol}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (_) => SafeArea(child: _Entrega(pedidoId: pedidoId, rol: rol)),
  );
}

class _Entrega extends StatefulWidget {
  final String pedidoId;
  final AppRole rol;

  const _Entrega({required this.pedidoId, required this.rol});

  @override
  State<_Entrega> createState() => _EntregaState();
}

class _EntregaState extends State<_Entrega> {
  final _servicio = RecepcionService();
  late Future<PedidoMostrador> _pedido = _servicio.pedido(widget.pedidoId);
  bool _revisada = false;
  bool _comprobante = true;
  bool _entregando = false;

  Future<void> _cobrar(PedidoMostrador p) async {
    final controller = PedidoDetalleController(pedido: p.pedido, rol: widget.rol);
    await controller.cargarPagos();
    if (!mounted) {
      controller.dispose();
      return;
    }
    final cobrado = await mostrarRegistrarPago(context, controller);
    controller.dispose();
    if (cobrado == true && mounted) setState(() => _pedido = _servicio.pedido(widget.pedidoId));
  }

  Future<void> _entregar(PedidoMostrador p) async {
    if (p.saldo > 0) {
      final seguir = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Queda saldo pendiente'),
          content: Text('Falta cobrar ${moneda(p.saldo)}. ¿Entregar la prenda de todas formas?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Volver')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Entregar igual')),
          ],
        ),
      );
      if (seguir != true) return;
    }
    setState(() => _entregando = true);
    if (!mounted) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await PedidoService().cambiarEstado(p.pedido.id, EstadoPedido.entregado);
      if (_comprobante) {
        final hoy = DateTime.now();
        await mensajeAlCliente(
          p.pedido,
          '🧾 Comprobante de entrega\n'
          '${p.pedido.encargo}\n'
          'Entregado el ${fechaLarga(hoy)} a las ${hoy.hour}:${hoy.minute.toString().padLeft(2, '0')}\n'
          'Total ${moneda(p.pedido.precioTotal)} · Pagado ${moneda(p.pagado)}'
          '${p.saldo > 0 ? ' · Saldo ${moneda(p.saldo)}' : ' · Pagado completo ✔'}\n'
          '¡Gracias por confiar en nosotros! Cuéntanos cómo te fue calificando tu pedido.',
        );
      }
      messenger.showSnackBar(const SnackBar(content: Text('Prenda entregada. El cliente ya recibió la notificación.')));
      navigator.pop(true);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(mensajeDeError(e)), backgroundColor: AppColors.error));
      if (mounted) setState(() => _entregando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PedidoMostrador>(
      future: _pedido,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Padding(padding: const EdgeInsets.all(24), child: Text(mensajeDeError(snapshot.error!)));
        }
        final p = snapshot.data;
        if (p == null) {
          return const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()));
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(color: AppColors.niebla, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const Text('ENTREGA EN MOSTRADOR', style: AppTextos.etiquetaSuave),
              const SizedBox(height: 4),
              Text(p.pedido.encargo, style: AppTextos.titulo),
              const SizedBox(height: 4),
              Text(p.pedido.clienteNombre ?? 'Cliente', style: const TextStyle(color: AppColors.textGrey)),
              const SizedBox(height: 18),
              // 1. Pago
              _Paso(
                numero: 1,
                titulo: p.saldo > 0 ? 'Saldo pendiente: ${moneda(p.saldo)}' : 'Pagado completo',
                detalle: 'Total ${moneda(p.pedido.precioTotal)} · Pagado ${moneda(p.pagado)}',
                listo: p.saldo == 0,
                accion: p.saldo > 0
                    ? FilledButton(
                        onPressed: () => _cobrar(p),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          minimumSize: const Size(0, 38),
                        ),
                        child: const Text('COBRAR', style: TextStyle(letterSpacing: 1.2)),
                      )
                    : null,
              ),
              // 2. Revisión
              _Paso(
                numero: 2,
                titulo: 'Prenda revisada con el cliente',
                detalle: 'Talla, acabados y ajustes como se pidieron',
                listo: _revisada,
                accion: Switch(value: _revisada, onChanged: (v) => setState(() => _revisada = v)),
              ),
              // 3. Comprobante
              _Paso(
                numero: 3,
                titulo: 'Enviar comprobante por el chat',
                detalle: 'Con el total, lo pagado y la fecha de entrega',
                listo: _comprobante,
                accion: Switch(value: _comprobante, onChanged: (v) => setState(() => _comprobante = v)),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: !_revisada || _entregando ? null : () => _entregar(p),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                icon: _entregando
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.marfil))
                    : const Icon(Icons.task_alt_rounded),
                label: const Text('CONFIRMAR ENTREGA', style: TextStyle(letterSpacing: 1.6)),
              ),
              if (!_revisada)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Revisa la prenda con el cliente para confirmar.',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: AppColors.textGrey)),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Paso extends StatelessWidget {
  final int numero;
  final String titulo;
  final String detalle;
  final bool listo;
  final Widget? accion;

  const _Paso({required this.numero, required this.titulo, required this.detalle, required this.listo, this.accion});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: listo ? AppColors.lightGreen : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: listo ? AppColors.niebla : AppColors.lino),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: listo ? AppColors.musgo : AppColors.lino, shape: BoxShape.circle),
            child: listo
                ? const Icon(Icons.check_rounded, size: 17, color: AppColors.marfil)
                : Text('$numero', style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.musgo)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textDark)),
                const SizedBox(height: 2),
                Text(detalle, style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey)),
              ],
            ),
          ),
          ?accion,
        ],
      ),
    );
  }
}
