import 'package:flutter/material.dart';
import '../../controllers/client_chat_list_controller.dart';
import '../../core/sesion.dart';
import '../../shared/widgets/marca.dart';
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
  static const _inicio = 0, _chat = 3;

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
        bottomNavigationBar: ListenableBuilder(
          listenable: _chatList,
          builder: (context, _) => BarraInferiorMarca(
            indice: _currentIndex,
            onTap: _irA,
            items: [
              const ItemBarra(Icons.home_outlined, Icons.home_rounded, 'Inicio'),
              const ItemBarra(Icons.map_outlined, Icons.map_rounded, 'Mapa'),
              const ItemBarra(Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Pedidos'),
              ItemBarra(
                Icons.chat_bubble_outline_rounded,
                Icons.chat_bubble_rounded,
                'Chat',
                insignia: _chatList.totalNoLeidos,
              ),
              const ItemBarra(Icons.person_outline_rounded, Icons.person_rounded, 'Perfil'),
            ],
          ),
        ),
      ),
    );
  }
}
