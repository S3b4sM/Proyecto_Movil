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
import 'agenda/agenda_view.dart';
import 'chat/abrir_chat.dart';
import 'chat/tailor_chat_list_view.dart';
import 'orders/pedido_detalle_view.dart';
import 'clients/tailor_clients_view.dart';
import 'tailor_home_view.dart';
import 'tailor_orders_dashboard_view.dart';
import 'tailor_profile_view.dart';

/// Pantalla principal del personal del taller: Inicio, Clientes, Pedidos,
/// Agenda y Chat. "Mi Negocio" se abre desde el ícono de la tienda en el
/// Inicio.
class TailorMainView extends StatefulWidget {
  final String tallerId;
  final AppRole rol;

  const TailorMainView({
    super.key,
    this.tallerId = '',
    this.rol = AppRole.tailor,
  });

  @override
  State<TailorMainView> createState() => _TailorMainViewState();
}

class _TailorMainViewState extends State<TailorMainView> {
  static const _inicio = 0, _clientes = 1, _pedidos = 2, _agenda = 3, _chat = 4;

  int _currentIndex = _inicio;

  // Aumenta al volver a Inicio para que recargue los datos
  int _recargaInicio = 0;

  // Conversaciones del taller para la pestaña Chat
  late final ChatListController _chatController = ChatListController(
    tallerId: widget.tallerId,
    rol: widget.rol,
  );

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

  void _irA(int index) {
    setState(() {
      if (index == _inicio && index != _currentIndex) _recargaInicio++;
      _currentIndex = index;
    });
  }

  /// "Mi Negocio" como página aparte (con Finanzas para recepción).
  void _abrirNegocio() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TailorProfileView(
          tallerId: widget.tallerId,
          accionesExtra: [
            if (widget.rol == AppRole.receptionist)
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
      navigator.push(MaterialPageRoute(builder: (_) => PedidoDetalleView(pedido: pedido, rol: widget.rol)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(mensajeDeError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Vistas asociadas a cada pestaña de la barra inferior
    final List<Widget> pages = [
      TailorHomeView(
        // 0: Inicio
        tallerId: widget.tallerId,
        rol: widget.rol,
        recarga: _recargaInicio,
        onVerPedidos: () => _irA(_pedidos),
        onVerClientes: () => _irA(_clientes),
        onVerChat: () => _irA(_chat),
        onVerPerfil: _abrirNegocio,
        onNotificacion: _abrirNotificacion,
      ),
      TailorClientsView(
        // 1: Clientes
        tallerId: widget.tallerId,
        rol: widget.rol,
        onEscribirCliente: (clienteId) => abrirChatConCliente(context, _chatController, clienteId),
      ),
      TailorOrdersDashboardView(tallerId: widget.tallerId, rol: widget.rol), // 2: Pedidos
      AgendaView(
        // 3: Agenda
        tallerId: widget.tallerId,
        rol: widget.rol,
        onEscribirCliente: (clienteId) => abrirChatConCliente(context, _chatController, clienteId),
      ),
      TailorChatListView(controller: _chatController), // 4: Chat
    ];

    // Botón atrás del teléfono: desde otra pestaña vuelve al Inicio; desde
    // el Inicio cierra la sesión y sale de la app (core/sesion.dart)
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_currentIndex != _inicio) {
          _irA(_inicio);
        } else {
          salirDeLaApp();
        }
      },
      child: Scaffold(
        body: IndexedStack(index: _currentIndex, children: pages),
        bottomNavigationBar: ListenableBuilder(
          listenable: _chatController,
          builder: (context, _) => BarraInferiorMarca(
            indice: _currentIndex,
            onTap: _irA,
            items: [
              const ItemBarra(Icons.home_outlined, Icons.home_rounded, 'Inicio'),
              const ItemBarra(Icons.people_outline_rounded, Icons.people_rounded, 'Clientes'),
              const ItemBarra(Icons.content_cut_outlined, Icons.content_cut_rounded, 'Pedidos'),
              const ItemBarra(Icons.calendar_month_outlined, Icons.calendar_month_rounded, 'Agenda'),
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
