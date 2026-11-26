import 'package:flutter/material.dart';

import '../../controllers/chat_list_controller.dart';
import '../../core/app_colors.dart';
import '../../core/sesion.dart';
import '../../models/usuario.dart';
import '../../shared/widgets/marca.dart';
import '../tailor/chat/tailor_chat_list_view.dart';
import 'home/admin_home_view.dart';
import 'orders/admin_orders_view.dart';
import 'finances/admin_finances_view.dart';
import 'team/admin_team_view.dart';

class AdminMainView extends StatefulWidget {
  final String tallerId;

  const AdminMainView({super.key, this.tallerId = ''});

  @override
  State<AdminMainView> createState() => _AdminMainViewState();
}

class _AdminMainViewState extends State<AdminMainView> {
  static const _inicio = 0;

  int _currentIndex = _inicio;

  // Conversaciones del taller para la pestaña Chats (la misma lista que
  // usan el sastre y la recepción: tiempo real, nuevo chat y eliminar)
  late final ChatListController _chatController = ChatListController( 
    tallerId: widget.tallerId,
    rol: AppRole.admin,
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

  void _irA(int index) => setState(() => _currentIndex = index);

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      AdminHomeView(
        tallerId: widget.tallerId,
        onNavigate: _irA,
      ), // 0: Dashboard
      AdminOrdersView(tallerId: widget.tallerId), // 1: Pedidos
      AdminFinancesView(tallerId: widget.tallerId), // 2: Finanzas
      AdminTeamView(tallerId: widget.tallerId), // 3: Equipo
      TailorChatListView(controller: _chatController), // 4: Chats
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
        backgroundColor: AppColors.bgColor,
        body: IndexedStack(index: _currentIndex, children: pages),
        bottomNavigationBar: ListenableBuilder(
          listenable: _chatController,
          builder: (context, _) => BarraInferiorMarca(
            indice: _currentIndex,
            onTap: _irA,
            items: [
              const ItemBarra(
                Icons.dashboard_outlined,
                Icons.dashboard_rounded,
                'Inicio',
              ),
              const ItemBarra(
                Icons.content_cut_outlined,
                Icons.content_cut_rounded,
                'Pedidos',
              ),
              const ItemBarra(
                Icons.account_balance_wallet_outlined,
                Icons.account_balance_wallet_rounded,
                'Finanzas',
              ),
              const ItemBarra(
                Icons.groups_outlined,
                Icons.groups_rounded,
                'Equipo',
              ),
              ItemBarra(
                Icons.chat_bubble_outline_rounded,
                Icons.chat_bubble_rounded,
                'Chats',
                insignia: _chatController.totalNoLeidos,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
