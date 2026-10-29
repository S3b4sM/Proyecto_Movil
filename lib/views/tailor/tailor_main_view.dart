import 'package:flutter/material.dart';
import 'tailor_orders_dashboard_view.dart';
import 'tailor_clients_view.dart';
import 'tailor_profile_view.dart';
import '../tailor/chat/tailor_chat_list_view.dart';
import '../../../controllers/chat_list_controller.dart';
import '../../../models/usuario.dart';

class TailorMainView extends StatefulWidget {
  final String tallerId;

  const TailorMainView({
    super.key,
    this.tallerId = '',
  });

  @override
  State<TailorMainView> createState() => _TailorMainViewState();
}

class _TailorMainViewState extends State<TailorMainView> {
  int _currentIndex = 0;

  late final ChatListController _chatController = ChatListController(
    tallerId: widget.tallerId,
    rol: AppRole.tailor,
  );

  @override
  Widget build(BuildContext context) {
    // Vistas asociadas a cada pestaña de la barra inferior
    final List<Widget> pages = [
      TailorOrdersDashboardView(tallerId: widget.tallerId), // 0: Inicio
      TailorClientsView(tallerId: widget.tallerId),        // 1: Clientes (Módulo activo)
      TailorOrdersDashboardView(tallerId: widget.tallerId), // 2: Pedidos (Gestión y botón de nuevo pedido)
      TailorChatListView(controller: _chatController),     // 3: Chat
      TailorProfileView(tallerId: widget.tallerId),        // 4: Perfil / Mi Negocio
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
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
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          selectedItemColor: const Color(0xFF1A4331), // Verde Esmeralda principal
          unselectedItemColor: Colors.grey.shade400,
          selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11),
          unselectedLabelStyle: const TextStyle(fontSize: 11),
          elevation: 0,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: 'Inicio',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.people_outline),
              activeIcon: Icon(Icons.people),
              label: 'Clientes',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.assignment_outlined),
              activeIcon: Icon(Icons.assignment),
              label: 'Pedidos',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.chat_bubble_outline),
              activeIcon: Icon(Icons.chat_bubble),
              label: 'Chat',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline),
              activeIcon: Icon(Icons.person),
              label: 'Perfil',
            ),
          ],
        ),
      ),
    );
  }
}