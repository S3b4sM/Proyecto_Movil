import 'package:flutter/material.dart';
import '../../controllers/chat_list_controller.dart';
import '../../controllers/tailor_orders_controller.dart';
import '../../core/app_colors.dart';
import '../../models/pedido.dart';
import '../../models/usuario.dart';
import 'chat/abrir_chat.dart';
import 'chat/tailor_chat_list_view.dart';
import 'orders/tailor_orders_view.dart';
import 'clients/tailor_clients_view.dart';
import 'tailor_home_view.dart';
import 'profile/sastre_perfil_view.dart';

class TailorMainView extends StatefulWidget {
  final String tallerId;
  final AppRole rol;

  /// Solo para pruebas y vistas previas.
  final ChatListController? chatListController;

  const TailorMainView({
    super.key,
    required this.tallerId,
    required this.rol,
    this.chatListController,
  });

  @override
  State<TailorMainView> createState() => _TailorMainViewState();
}

class _TailorMainViewState extends State<TailorMainView> {
  static const _inicio = 0, _clientes = 1, _pedidos = 2, _chat = 3;

  int _currentIndex = _inicio;

  // Se incrementan al volver a Inicio o Pedidos para que recarguen
  int _recargaInicio = 0;
  int _recargaPedidos = 0;
  int _recargaClientes = 0;

  // Vive con la pantalla principal: mantiene al día el contador de no
  // leídos de la pestaña Chat aunque no esté abierta.
  late final ChatListController _chatList;

  // Compartido con Pedidos para que el Perfil pueda abrirla filtrada
  late final TailorOrdersController _pedidosController;

  @override
  void initState() {
    super.initState();
    _chatList = widget.chatListController ??
        ChatListController(tallerId: widget.tallerId, rol: widget.rol);
    _chatList.iniciar();
    _pedidosController = TailorOrdersController(tallerId: widget.tallerId);
  }

  @override
  void dispose() {
    if (widget.chatListController == null) _chatList.dispose();
    _pedidosController.dispose();
    super.dispose();
  }

  /// Abre Pedidos con un estado, o con los activos si [estado] es null.
  void _verPedidos(EstadoPedido? estado) {
    if (estado == null) {
      _pedidosController.verActivos();
    } else {
      _pedidosController.cambiarFiltro(estado);
    }
    _irA(_pedidos);
  }

  void _irA(int index) {
    setState(() {
      if (index != _currentIndex) {
        if (index == _inicio) _recargaInicio++;
        if (index == _pedidos) _recargaPedidos++;
        if (index == _clientes) _recargaClientes++;
        // Puede haber clientes nuevos para iniciar chats
        if (index == _chat) _chatList.recargarClientes();
      }
      _currentIndex = index;
    });
  }

  void _escribirCliente(String clienteId) {
    abrirChatConCliente(context, _chatList, clienteId);
  }

  @override
  Widget build(BuildContext context) {
    // Vistas asociadas a cada pestaña de la barra inferior
    final List<Widget> pages = [
      TailorHomeView(
        tallerId: widget.tallerId,
        recarga: _recargaInicio,
        onVerPedidos: () => _irA(_pedidos),
        onVerClientes: () => _irA(_clientes),
      ),
      TailorClientsView(
        tallerId: widget.tallerId,
        rol: widget.rol,
        recarga: _recargaClientes,
        onEscribirCliente: _escribirCliente,
      ),
      TailorOrdersView(
        tallerId: widget.tallerId,
        rol: widget.rol,
        recarga: _recargaPedidos,
        onEscribirCliente: _escribirCliente,
        controller: _pedidosController,
      ),
      TailorChatListView(controller: _chatList),
      SastrePerfilView(
        tallerId: widget.tallerId,
        rol: widget.rol,
        onVerPedidos: _verPedidos,
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.fondo,
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: ListenableBuilder(
          listenable: _chatList,
          builder: (context, _) => BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: _irA,
            type: BottomNavigationBarType.fixed,
            backgroundColor: Colors.white,
            selectedItemColor: AppColors.verde,
            unselectedItemColor: Colors.grey.shade400,
            selectedLabelStyle:
                const TextStyle(fontWeight: FontWeight.w600, fontSize: 11),
            unselectedLabelStyle: const TextStyle(fontSize: 11),
            elevation: 0,
            items: [
              const BottomNavigationBarItem(
                icon: Icon(Icons.home_outlined),
                activeIcon: Icon(Icons.home),
                label: 'Inicio',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.people_outline),
                activeIcon: Icon(Icons.people),
                label: 'Clientes',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.assignment_outlined),
                activeIcon: Icon(Icons.assignment),
                label: 'Pedidos',
              ),
              BottomNavigationBarItem(
                icon: _ConInsignia(
                  cantidad: _chatList.totalNoLeidos,
                  child: const Icon(Icons.chat_bubble_outline),
                ),
                activeIcon: _ConInsignia(
                  cantidad: _chatList.totalNoLeidos,
                  child: const Icon(Icons.chat_bubble),
                ),
                label: 'Chat',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.person_outline),
                activeIcon: Icon(Icons.person),
                label: 'Perfil',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Icono con el número de mensajes sin leer.
class _ConInsignia extends StatelessWidget {
  final int cantidad;
  final Widget child;

  const _ConInsignia({required this.cantidad, required this.child});

  @override
  Widget build(BuildContext context) {
    return Badge(
      isLabelVisible: cantidad > 0,
      backgroundColor: AppColors.error,
      label: Text(cantidad > 99 ? '99+' : '$cantidad'),
      child: child,
    );
  }
}
