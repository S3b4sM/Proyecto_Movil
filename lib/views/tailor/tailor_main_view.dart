import 'package:flutter/material.dart';

import '../../controllers/chat_list_controller.dart';
import '../../models/usuario.dart';
import 'chat/tailor_chat_list_view.dart';
import 'tailor_home_view.dart';
import 'tailor_orders_dashboard_view.dart';
import 'tailor_clients_view.dart';
import 'tailor_profile_view.dart';
import '../admin/finances/admin_finances_view.dart';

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
  static const _inicio = 0, _clientes = 1, _pedidos = 2, _chat = 3, _perfil = 4;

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
        onVerPerfil: () => _irA(_perfil),
      ),
      TailorClientsView(
        tallerId: widget.tallerId,
      ), // 1: Clientes (Módulo activo)
      TailorOrdersDashboardView(
        tallerId: widget.tallerId,
        rol: widget.rol,
      ), // 2: Pedidos
      TailorChatListView(controller: _chatController), // 3: Chat
      Stack(
        children: [
          TailorProfileView(tallerId: widget.tallerId),
          if (widget.rol == AppRole.receptionist)
            Positioned(
              top: MediaQuery.paddingOf(context).top,
              left: 8,
              child: IconButton(
                tooltip: 'Finanzas',
                icon: const Icon(
                  Icons.account_balance_wallet_outlined,
                  color: Color(0xFF1A4331),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('Finanzas')),
                      body: AdminFinancesView(tallerId: widget.tallerId),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ), // 4: Perfil / Mi Negocio
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: IndexedStack(index: _currentIndex, children: pages),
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
          onTap: _irA,
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          selectedItemColor: const Color(
            0xFF1A4331,
          ), // Verde Esmeralda principal
          unselectedItemColor: Colors.grey.shade400,
          selectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 11,
          ),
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
