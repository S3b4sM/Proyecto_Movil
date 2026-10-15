import 'package:flutter/material.dart';
import 'package:modistapp/views/client/widgets/placeholder.dart';
import 'map/client_map_view.dart';

/// Controlador principal de la navegación para el rol de Cliente.
/// Utiliza un [BottomNavigationBar] con 5 pestañas y un [IndexedStack]
/// para preservar el estado de cada vista.
class ClientMainView extends StatefulWidget {
  final int initialIndex;

  const ClientMainView({
    super.key,
    this.initialIndex = 1, // Por defecto inicia en Mapa según la tarea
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
          PlaceHolder(primaryGreen: primaryGreen, title: 'Inicio', icon: Icons.home_outlined, description: 'Explora novedades, sastres destacados y promociones.'),

          // 1. Mapa (conectado a la vista del mapa)
          const ClientMapView(),

          // 2. Pedidos
          PlaceHolder(primaryGreen: primaryGreen, title: 'Mis Pedidos', icon: Icons.receipt_long_outlined, description: 'Consulta el estado y avance de tus prendas a medida.'),

          // 3. Chat
          PlaceHolder(primaryGreen: primaryGreen, title: 'Mensajes', icon: Icons.chat_bubble_outline, description: 'Comunícate directamente con tus sastres de confianza.'),

          // 4. Perfil
          PlaceHolder(primaryGreen: primaryGreen, title: 'Mi Perfil', icon: Icons.person_outline, description: 'Gestiona tus medidas anatómicas, direcciones y cuenta.'),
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
        child: BottomNavigationBar(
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
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.normal),
          elevation: 0,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: 'Inicio',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.map_outlined),
              activeIcon: Icon(Icons.map),
              label: 'Mapa',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.receipt_long_outlined),
              activeIcon: Icon(Icons.receipt_long),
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