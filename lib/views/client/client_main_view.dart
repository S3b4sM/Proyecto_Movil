import 'package:flutter/material.dart';
import '../../controllers/client_chat_list_controller.dart';
import '../../core/app_colors.dart';
import 'home/client_home_view.dart';
import 'map/client_map_view.dart';
import 'orders/client_orders_view.dart';
import 'chat/client_chat_view.dart';
import 'profile/client_profile_view.dart';

/// Controlador principal de la navegación para el rol de Cliente.
/// Utiliza un [BottomNavigationBar] con 5 pestañas y un [IndexedStack]
/// para preservar el estado de cada vista.
class ClientMainView extends StatefulWidget {
  final int initialIndex;

  /// Solo para pruebas y vistas previas.
  final ClientChatListController? chatListController;

  const ClientMainView({
    super.key,
    this.initialIndex = 0, // Inicia en la pestaña Inicio
    this.chatListController,
  });

  @override
  State<ClientMainView> createState() => _ClientMainViewState();
}

class _ClientMainViewState extends State<ClientMainView> {
  static const _chat = 3;
  static const Color inactiveGrey = Color(0xFF94A3B8);

  late int _currentIndex;

  // Vive con la pantalla principal: mantiene al día el contador de no
  // leídos de la pestaña Chat aunque no esté abierta.
  late final ClientChatListController _chatList;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _chatList = widget.chatListController ?? ClientChatListController();
    _chatList.iniciar();
  }

  @override
  void dispose() {
    if (widget.chatListController == null) _chatList.dispose();
    super.dispose();
  }

  void _irA(int index) {
    // Un taller pudo haberlo registrado mientras tanto
    if (index == _chat && index != _currentIndex) _chatList.recargarRegistros();
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          // 0. Inicio
          ClientHomeView(onNavigate: _irA),

          // 1. Mapa
          const ClientMapView(),

          // 2. Pedidos
          ClientOrdersView(onNavigate: _irA),

          // 3. Chat
          ClientChatView(controller: _chatList),

          // 4. Perfil
          const ClientProfileView(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 16,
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
            unselectedItemColor: inactiveGrey,
            selectedFontSize: 12,
            unselectedFontSize: 12,
            selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold),
            unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.normal),
            elevation: 0,
            items: [
              const BottomNavigationBarItem(
                icon: Icon(Icons.home_outlined),
                activeIcon: Icon(Icons.home),
                label: 'Inicio',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.map_outlined),
                activeIcon: Icon(Icons.map),
                label: 'Mapa',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.receipt_long_outlined),
                activeIcon: Icon(Icons.receipt_long),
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
