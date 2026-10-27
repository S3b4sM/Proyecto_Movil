import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import 'home/client_home_view.dart';
import 'map/client_map_view.dart';
import 'orders/client_orders_view.dart';
import 'chat/client_chat_view.dart';
import 'chat/chat_store.dart';
import 'profile/client_profile_view.dart';

/// Controlador principal de la navegación para el rol de Cliente.
/// Utiliza un [BottomNavigationBar] con 5 pestañas y un [IndexedStack]
/// para preservar el estado de cada vista.
class ClientMainView extends StatefulWidget {
  final int initialIndex;

  const ClientMainView({
    super.key,
    this.initialIndex = 0, // Inicia en la pestaña Inicio
  });

  @override
  State<ClientMainView> createState() => _ClientMainViewState();
}

class _ClientMainViewState extends State<ClientMainView> {
  late int _currentIndex;

  static const Color primaryGreen = Color(0xFF1A4331);
  static const Color inactiveGrey = Color(0xFF94A3B8);

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          // 0. Inicio
          ClientHomeView(
            onNavigate: (index) => setState(() => _currentIndex = index),
          ),

          // 1. Mapa
          const ClientMapView(),

          // 2. Pedidos
          ClientOrdersView(
            onNavigate: (index) => setState(() => _currentIndex = index),
          ),

          // 3. Chat
          const ClientChatView(),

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
          listenable: ChatStore.instance,
          builder: (context, _) => BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: (index) {
              setState(() {
                _currentIndex = index;
              });
            },
            type: BottomNavigationBarType.fixed,
            backgroundColor: Colors.white,
            selectedItemColor: primaryGreen,
            unselectedItemColor: inactiveGrey,
            selectedFontSize: 12,
            unselectedFontSize: 12,
            selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold),
            unselectedLabelStyle: const TextStyle(
              fontWeight: FontWeight.normal,
            ),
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
                icon: _iconoChat(Icons.chat_bubble_outline),
                activeIcon: _iconoChat(Icons.chat_bubble),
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

  /// Ícono de Chat con el número de mensajes sin leer
  Widget _iconoChat(IconData icono) {
    final noLeidos = ChatStore.instance.totalNoLeidos;
    return Badge(
      isLabelVisible: noLeidos > 0,
      label: Text('$noLeidos'),
      backgroundColor: AppColors.danger,
      child: Icon(icono),
    );
  }
}
