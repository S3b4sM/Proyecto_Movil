import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import 'home/admin_home_view.dart';
import 'orders/admin_orders_view.dart';
import 'finances/admin_finances_view.dart';
import 'team/admin_team_view.dart';
import 'chat/admin_chat_view.dart';

class AdminMainView extends StatefulWidget {
  final String tallerId;

  const AdminMainView({
    super.key,
    this.tallerId = '',
  });

  @override
  State<AdminMainView> createState() => _AdminMainViewState();
}

class _AdminMainViewState extends State<AdminMainView> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      AdminHomeView(
        tallerId: widget.tallerId,
        onNavigate: (index) => setState(() => _currentIndex = index),
      ), // 0: Dashboard
      AdminOrdersView(tallerId: widget.tallerId),    // 1: Pedidos
      AdminFinancesView(tallerId: widget.tallerId),  // 2: Finanzas
      AdminTeamView(tallerId: widget.tallerId),      // 3: Equipo
      AdminChatView(tallerId: widget.tallerId),      // 4: Chats
    ];

    return Scaffold(
      backgroundColor: AppColors.bgColor,
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 16,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) {
            setState(() => _currentIndex = index);
          },
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          selectedItemColor: AppColors.primaryGreen,
          unselectedItemColor: AppColors.textGrey,
          selectedFontSize: 12,
          unselectedFontSize: 12,
          selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold),
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.normal),
          elevation: 0,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_outlined),
              activeIcon: Icon(Icons.dashboard),
              label: 'Inicio',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.assignment_outlined),
              activeIcon: Icon(Icons.assignment),
              label: 'Pedidos',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.account_balance_wallet_outlined),
              activeIcon: Icon(Icons.account_balance_wallet),
              label: 'Finanzas',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.group_outlined),
              activeIcon: Icon(Icons.group),
              label: 'Equipo',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.chat_bubble_outline),
              activeIcon: Icon(Icons.chat_bubble),
              label: 'Chats',
            ),
          ],
        ),
      ),
    );
  }
}
