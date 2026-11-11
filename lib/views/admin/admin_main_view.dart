import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import '../../shared/widgets/marca.dart';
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
      bottomNavigationBar: BarraInferiorMarca(
        indice: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        items: const [
          ItemBarra(Icons.dashboard_outlined, Icons.dashboard_rounded, 'Inicio'),
          ItemBarra(Icons.content_cut_outlined, Icons.content_cut_rounded, 'Pedidos'),
          ItemBarra(Icons.account_balance_wallet_outlined, Icons.account_balance_wallet_rounded, 'Finanzas'),
          ItemBarra(Icons.groups_outlined, Icons.groups_rounded, 'Equipo'),
          ItemBarra(Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded, 'Chats'),
        ],
      ),
    );
  }
}
