import 'package:flutter/material.dart';

import '../../controllers/chat_list_controller.dart';
import '../../core/app_colors.dart';
import '../../core/sesion.dart';
import '../../core/app_error.dart';
import '../../models/notificacion.dart';
import '../../models/usuario.dart';
import '../../services/pedido_service.dart';
import '../../shared/widgets/marca.dart';
import '../admin/finances/admin_finances_view.dart';
import '../tailor/agenda/agenda_view.dart';
import '../tailor/chat/abrir_chat.dart';
import '../tailor/chat/tailor_chat_list_view.dart';
import '../tailor/orders/pedido_detalle_view.dart';
import '../tailor/clients/tailor_clients_view.dart';
import '../tailor/tailor_orders_dashboard_view.dart';
import '../tailor/tailor_profile_view.dart';
import 'recepcion_hoy_view.dart';

/// "El Mostrador": pantalla principal de la recepcionista.
/// Hoy, Agenda, Pedidos, Clientes y Chat.
class RecepcionMainView extends StatefulWidget {
  final String tallerId;

  const RecepcionMainView({super.key, required this.tallerId});

  @override
  State<RecepcionMainView> createState() => _RecepcionMainViewState();
}

class _RecepcionMainViewState extends State<RecepcionMainView> {
  // Pestañas: 0 Hoy, 1 Agenda, 2 Pedidos, 3 Clientes, 4 Chat.
  static const _hoy = 0, _agenda = 1, _chat = 4;
  static const _rol = AppRole.receptionist;

  int _indice = _hoy;

  late final ChatListController _chatController = ChatListController(tallerId: widget.tallerId, rol: _rol);

  @override
  void initState() {
    super.initState();
    _chatController.iniciar();
  }

  @override
  void dispose() {
    _chatController.dispose();
    super.dispose();
  }

  void _irA(int indice) => setState(() => _indice = indice);

  void _escribirCliente(String clienteId) => abrirChatConCliente(context, _chatController, clienteId);

  /// "Mi Negocio" con acceso a Finanzas.
  void _abrirNegocio() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TailorProfileView(
          tallerId: widget.tallerId,
          accionesExtra: [
            IconButton(
              tooltip: 'Finanzas',
              icon: const Icon(Icons.account_balance_wallet_outlined, color: AppColors.musgo),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => Scaffold(
                    appBar: AppBar(title: const Text('Finanzas')),
                    body: AdminFinancesView(tallerId: widget.tallerId),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Lleva a lo que avisa la notificación: el chat, la agenda o el pedido.
  Future<void> _abrirNotificacion(Notificacion n) async {
    if (n.tipo == 'mensaje') {
      _irA(_chat);
      final conversacion = _chatController.conversaciones.where((c) => c.id == n.conversacionId).firstOrNull;
      if (conversacion != null) abrirConversacion(context, _chatController, conversacion);
      return;
    }
    if (n.tipo == 'cita') {
      _irA(_agenda);
      return;
    }
    final pedidoId = n.pedidoId;
    if (pedidoId == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final pedido = await PedidoService().obtenerPedido(pedidoId);
      navigator.push(MaterialPageRoute(builder: (_) => PedidoDetalleView(pedido: pedido, rol: _rol)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(mensajeDeError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final paginas = <Widget>[
      RecepcionHoyView(
        tallerId: widget.tallerId,
        onIrA: _irA,
        onNotificacion: _abrirNotificacion,
        onEscribirCliente: _escribirCliente,
        onAbrirNegocio: _abrirNegocio,
      ),
      AgendaView(tallerId: widget.tallerId, rol: _rol, onEscribirCliente: _escribirCliente),
      TailorOrdersDashboardView(tallerId: widget.tallerId, rol: _rol),
      TailorClientsView(tallerId: widget.tallerId, rol: _rol, onEscribirCliente: _escribirCliente),
      TailorChatListView(controller: _chatController),
    ];

    // Botón atrás del teléfono: desde otra pestaña vuelve al Inicio; desde
    // el Inicio cierra la sesión y sale de la app (core/sesion.dart)
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_indice != _hoy) {
          _irA(_hoy);
        } else {
          salirDeLaApp();
        }
      },
      child: Scaffold(
        body: IndexedStack(index: _indice, children: paginas),
        bottomNavigationBar: ListenableBuilder(
          listenable: _chatController,
          builder: (context, _) => BarraInferiorMarca(
            indice: _indice,
            onTap: _irA,
            items: [
              const ItemBarra(Icons.today_outlined, Icons.today_rounded, 'Hoy'),
              const ItemBarra(Icons.calendar_month_outlined, Icons.calendar_month_rounded, 'Agenda'),
              const ItemBarra(Icons.content_cut_outlined, Icons.content_cut_rounded, 'Pedidos'),
              const ItemBarra(Icons.people_outline_rounded, Icons.people_rounded, 'Clientes'),
              ItemBarra(
                Icons.chat_bubble_outline_rounded,
                Icons.chat_bubble_rounded,
                'Chat',
                insignia: _chatController.totalNoLeidos,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
