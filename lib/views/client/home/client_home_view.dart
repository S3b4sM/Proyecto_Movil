import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Vista de Inicio del Cliente: Panel de control con la próxima entrega,
/// accesos rápidos, pedidos en curso y sastrerías asociadas.
class ClientHomeView extends StatefulWidget {
  /// Callback para cambiar de pestaña en [ClientMainView]
  /// (0 Inicio, 1 Mapa, 2 Pedidos, 3 Chat, 4 Perfil).
  final ValueChanged<int>? onNavigate;

  const ClientHomeView({super.key, this.onNavigate});

  @override
  State<ClientHomeView> createState() => _ClientHomeViewState();
}

class _ClientHomeViewState extends State<ClientHomeView> {
  static const Color primaryGreen = Color(0xFF1A4331);
  static const Color accentGreen = Color(0xFF2D6A4F);
  static const Color lightGreen = Color(0xFFE8F5E9);
  static const Color gold = Color(0xFFD4A373);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textGrey = Color(0xFF64748B);
  static const Color bgColor = Color(0xFFF8FAFC);
  static const Color borderColor = Color(0xFFE2E8F0);

  // Índices de las pestañas en ClientMainView
  static const int _tabMapa = 1;
  static const int _tabPedidos = 2;
  static const int _tabChat = 3;
  static const int _tabPerfil = 4;

  static const List<String> _meses = [
    'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun',
    'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic',
  ];

  // Etapas del proceso de confección (en orden)
  static const List<String> _etapas = [
    'Pendiente',
    'Toma de medidas',
    'En Proceso',
    'En Confección',
    'Listo para entrega',
  ];

  // Mock data: Pedidos en curso del cliente
  final List<Map<String, dynamic>> _pedidosEnCurso = [
    {
      'id': 'PED-1024',
      'prenda': 'Traje Azul Marino',
      'tipo': 'Alta Sastrería (2 piezas)',
      'taller': 'Sastrería La Elegancia',
      'estado': 'En Confección',
      'fechaEntrega': DateTime(2026, 10, 28),
      'costo': '\$ 420.000',
      'icono': Icons.checkroom_outlined,
    },
    {
      'id': 'PED-1029',
      'prenda': 'Camisa de Lino Blanco',
      'tipo': 'Camisería a Medida',
      'taller': 'El Taller de Don Manuel',
      'estado': 'En Proceso',
      'fechaEntrega': DateTime(2026, 11, 2),
      'costo': '\$ 130.000',
      'icono': Icons.dry_cleaning_outlined,
    },
    {
      'id': 'PED-1033',
      'prenda': 'Ajuste de Vestido de Gala',
      'tipo': 'Entalle y Bastas',
      'taller': 'Sastrería & Modas Camila',
      'estado': 'Pendiente',
      'fechaEntrega': DateTime(2026, 11, 5),
      'costo': '\$ 65.000',
      'icono': Icons.straighten_outlined,
    },
  ];

  // Mock data: Talleres asociados con el cliente (por pedidos previos o activos)
  final List<Map<String, dynamic>> _misTalleres = [
    {
      'nombre': 'El Taller de Don Manuel',
      'especialidad': 'Alta Sastrería',
      'rating': 4.9,
      'pedidos': 3,
    },
    {
      'nombre': 'Sastrería La Elegancia',
      'especialidad': 'Trajes a Medida',
      'rating': 4.8,
      'pedidos': 2,
    },
    {
      'nombre': 'Sastrería & Modas Camila',
      'especialidad': 'Vestidos y Entalles',
      'rating': 4.7,
      'pedidos': 1,
    },
    {
      'nombre': 'Confecciones París',
      'especialidad': 'Camisería Fina',
      'rating': 4.6,
      'pedidos': 1,
    },
    {
      'nombre': 'Arreglos El Diamante',
      'especialidad': 'Ajustes Rápidos',
      'rating': 4.5,
      'pedidos': 1,
    },
  ];

  // Mock data: Notificaciones recientes
  final List<Map<String, dynamic>> _notificaciones = [
    {
      'titulo': 'Tu traje está casi listo',
      'detalle': 'Sastrería La Elegancia terminó el saco de tu Traje Azul Marino.',
      'hace': 'Hace 2 h',
      'icono': Icons.checkroom_outlined,
      'leida': false,
    },
    {
      'titulo': 'Nuevo mensaje',
      'detalle': 'El Taller de Don Manuel: "¿Prefiere botones nacarados?"',
      'hace': 'Hace 5 h',
      'icono': Icons.chat_bubble_outline,
      'leida': false,
    },
    {
      'titulo': 'Pedido confirmado',
      'detalle': 'Sastrería & Modas Camila aceptó tu pedido PED-1033.',
      'hace': 'Ayer',
      'icono': Icons.verified_outlined,
      'leida': true,
    },
  ];

  static const List<String> _consejos = [
    'Cuelga tus sacos en perchas anchas para conservar la forma de los hombros.',
    'Lava las camisas de lino en agua fría y plánchalas aún húmedas.',
    'Deja descansar tus trajes 24 horas entre usos para que la tela recupere su forma.',
    'Guarda las prendas de lana con bolsitas de cedro para protegerlas de polillas.',
  ];

  int get _completados => 6;

  int get _notificacionesSinLeer =>
      _notificaciones.where((n) => n['leida'] == false).length;

  /// Pedidos ordenados por fecha de entrega más cercana
  List<Map<String, dynamic>> get _pedidosOrdenados {
    final lista = List<Map<String, dynamic>>.from(_pedidosEnCurso);
    lista.sort((a, b) =>
        (a['fechaEntrega'] as DateTime).compareTo(b['fechaEntrega'] as DateTime));
    return lista;
  }

  void _navegar(int tab) => widget.onNavigate?.call(tab);

  Future<void> _refrescar() async {
    // Punto de integración para recargar pedidos desde Supabase
    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    setState(() {});
  }

  // ==========================================
  // HELPERS DE FORMATO
  // ==========================================

  String _saludo() {
    final hora = DateTime.now().hour;
    if (hora < 12) return 'Buenos días';
    if (hora < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  String _formatearFecha(DateTime fecha) =>
      '${fecha.day.toString().padLeft(2, '0')} ${_meses[fecha.month - 1]} ${fecha.year}';

  int _diasRestantes(DateTime fecha) {
    final hoy = DateTime.now();
    final hoySinHora = DateTime(hoy.year, hoy.month, hoy.day);
    return DateTime(fecha.year, fecha.month, fecha.day).difference(hoySinHora).inDays;
  }

  String _textoDias(DateTime fecha) {
    final dias = _diasRestantes(fecha);
    if (dias < 0) return 'Retrasado ${-dias} ${-dias == 1 ? 'día' : 'días'}';
    if (dias == 0) return 'Entrega hoy';
    if (dias == 1) return 'Entrega mañana';
    return 'En $dias días';
  }

  double _progreso(String estado) {
    final i = _etapas.indexOf(estado);
    if (i < 0) return 0.1;
    return (i + 1) / _etapas.length;
  }

  Color _colorEstado(String estado) {
    switch (estado) {
      case 'En Confección':
        return const Color(0xFF15803D);
      case 'En Proceso':
        return const Color(0xFFB45309);
      case 'Listo para entrega':
        return const Color(0xFF1E40AF);
      default:
        return const Color(0xFF475569);
    }
  }

  Color _fondoEstado(String estado) {
    switch (estado) {
      case 'En Confección':
        return const Color(0xFFDCFCE7);
      case 'En Proceso':
        return const Color(0xFFFEF3C7);
      case 'Listo para entrega':
        return const Color(0xFFDBEAFE);
      default:
        return const Color(0xFFF1F5F9);
    }
  }

  String _iniciales(String nombre) {
    final palabras = nombre
        .split(' ')
        .where((p) => p.isNotEmpty && p[0].toUpperCase() != p[0].toLowerCase())
        .where((p) => !['el', 'la', 'de', 'del', 'los', 'las'].contains(p.toLowerCase()))
        .toList();
    if (palabras.isEmpty) return nombre.isNotEmpty ? nombre[0].toUpperCase() : '?';
    if (palabras.length == 1) return palabras.first[0].toUpperCase();
    return (palabras[0][0] + palabras[1][0]).toUpperCase();
  }

  // ==========================================
  // BUILD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final rawName = user?.userMetadata?['full_name'] as String?;
    final firstName = (rawName != null && rawName.trim().isNotEmpty)
        ? rawName.trim().split(' ').first
        : 'Cliente';
    final nombreCapitalizado =
        firstName[0].toUpperCase() + firstName.substring(1).toLowerCase();
    final pedidos = _pedidosOrdenados;

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: RefreshIndicator(
          color: primaryGreen,
          onRefresh: _refrescar,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(nombreCapitalizado),
                const SizedBox(height: 22),

                if (pedidos.isNotEmpty) ...[
                  _buildProximaEntrega(pedidos.first),
                  const SizedBox(height: 18),
                ],

                _buildResumen(),
                const SizedBox(height: 26),

                _buildSectionTitle('Accesos rápidos'),
                const SizedBox(height: 12),
                _buildAccesosRapidos(),
                const SizedBox(height: 28),

                _buildSectionTitle(
                  'Pedidos en curso',
                  actionLabel: 'Ver todos',
                  onAction: () => _navegar(_tabPedidos),
                ),
                const SizedBox(height: 12),
                if (pedidos.isEmpty)
                  _buildEmptyOrders()
                else
                  ...pedidos.map(_buildOrderTile),
                const SizedBox(height: 18),

                _buildSectionTitle(
                  'Tus sastres',
                  actionLabel: 'Explorar',
                  onAction: () => _navegar(_tabMapa),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 150,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    itemCount: _misTalleres.length,
                    itemBuilder: (context, index) =>
                        _buildTailorCard(_misTalleres[index]),
                  ),
                ),
                const SizedBox(height: 28),

                _buildBannerMapa(),
                const SizedBox(height: 18),

                _buildConsejo(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // ENCABEZADO: AVATAR, SALUDO Y NOTIFICACIONES
  // ==========================================
  Widget _buildHeader(String nombre) {
    return Row(
      children: [
        GestureDetector(
          onTap: () => _navegar(_tabPerfil),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [primaryGreen, accentGreen],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(color: gold, width: 2),
            ),
            child: Center(
              child: Text(
                nombre[0],
                style: const TextStyle(
                  fontFamily: 'Georgia',
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _saludo(),
                style: const TextStyle(fontSize: 13, color: textGrey),
              ),
              const SizedBox(height: 2),
              Text(
                nombre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: textDark,
                ),
              ),
            ],
          ),
        ),
        _buildIconCircle(
          icon: Icons.notifications_none_outlined,
          badge: _notificacionesSinLeer,
          onTap: _mostrarNotificaciones,
        ),
      ],
    );
  }

  Widget _buildIconCircle({
    required IconData icon,
    required VoidCallback onTap,
    int badge = 0,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: Colors.white,
          shape: const CircleBorder(side: BorderSide(color: borderColor)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(11),
              child: Icon(icon, color: textDark, size: 22),
            ),
          ),
        ),
        if (badge > 0)
          Positioned(
            right: -2,
            top: -2,
            child: Container(
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              decoration: BoxDecoration(
                color: const Color(0xFFDC2626),
                shape: BoxShape.circle,
                border: Border.all(color: bgColor, width: 2),
              ),
              child: Text(
                '$badge',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ==========================================
  // TARJETA DESTACADA: PRÓXIMA ENTREGA
  // ==========================================
  Widget _buildProximaEntrega(Map<String, dynamic> pedido) {
    final fecha = pedido['fechaEntrega'] as DateTime;
    final estado = pedido['estado'] as String;
    final progreso = _progreso(estado);

    return GestureDetector(
      onTap: () => _mostrarDetallePedido(pedido),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [primaryGreen, accentGreen],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: primaryGreen.withValues(alpha: 0.28),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Ícono decorativo de fondo
            Positioned(
              right: -18,
              top: -18,
              child: Icon(
                Icons.content_cut,
                size: 110,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: gold.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'PRÓXIMA ENTREGA',
                        style: TextStyle(
                          color: primaryGreen,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      _textoDias(fecha),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        pedido['icono'] as IconData,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pedido['prenda'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Georgia',
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            pedido['taller'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Text(
                      estado,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${(progreso * 100).round()}%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: progreso,
                    minHeight: 7,
                    backgroundColor: Colors.white.withValues(alpha: 0.18),
                    valueColor: const AlwaysStoppedAnimation(gold),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(Icons.event_outlined, color: Colors.white70, size: 15),
                    const SizedBox(width: 6),
                    Text(
                      _formatearFecha(fecha),
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const Spacer(),
                    const Text(
                      'Ver detalle',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(Icons.chevron_right, color: Colors.white, size: 18),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // RESUMEN: MÉTRICAS DEL CLIENTE
  // ==========================================
  Widget _buildResumen() {
    return Row(
      children: [
        Expanded(
          child: _buildStatTile(
            valor: '${_pedidosEnCurso.length}',
            etiqueta: 'Activos',
            icono: Icons.pending_actions_outlined,
            onTap: () => _navegar(_tabPedidos),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildStatTile(
            valor: '$_completados',
            etiqueta: 'Entregados',
            icono: Icons.task_alt_outlined,
            onTap: () => _navegar(_tabPedidos),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildStatTile(
            valor: '${_misTalleres.length}',
            etiqueta: 'Talleres',
            icono: Icons.storefront_outlined,
            onTap: () => _navegar(_tabMapa),
          ),
        ),
      ],
    );
  }

  Widget _buildStatTile({
    required String valor,
    required String etiqueta,
    required IconData icono,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icono, color: accentGreen, size: 20),
              const SizedBox(height: 10),
              Text(
                valor,
                style: const TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: textDark,
                ),
              ),
              Text(
                etiqueta,
                style: const TextStyle(fontSize: 11.5, color: textGrey),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // ACCESOS RÁPIDOS
  // ==========================================
  Widget _buildAccesosRapidos() {
    final accesos = [
      (Icons.add_circle_outline, 'Nuevo\npedido', _tabMapa),
      (Icons.receipt_long_outlined, 'Mis\npedidos', _tabPedidos),
      (Icons.chat_bubble_outline, 'Mensajes', _tabChat),
      (Icons.straighten, 'Mis\nmedidas', _tabPerfil),
    ];

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: accesos
          .map((a) => _buildAccesoItem(icono: a.$1, etiqueta: a.$2, tab: a.$3))
          .toList(),
    );
  }

  Widget _buildAccesoItem({
    required IconData icono,
    required String etiqueta,
    required int tab,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _navegar(tab),
      child: SizedBox(
        width: 74,
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: lightGreen,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(icono, color: primaryGreen, size: 26),
            ),
            const SizedBox(height: 8),
            Text(
              etiqueta,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: textDark,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TÍTULO DE SECCIÓN
  // ==========================================
  Widget _buildSectionTitle(String titulo, {String? actionLabel, VoidCallback? onAction}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            titulo,
            style: const TextStyle(
              fontFamily: 'Georgia',
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: textDark,
            ),
          ),
        ),
        if (actionLabel != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: primaryGreen,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  actionLabel,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const Icon(Icons.chevron_right, size: 18),
              ],
            ),
          ),
      ],
    );
  }

  // ==========================================
  // PEDIDOS EN CURSO
  // ==========================================
  Widget _buildOrderTile(Map<String, dynamic> pedido) {
    final estado = pedido['estado'] as String;
    final fecha = pedido['fechaEntrega'] as DateTime;
    final color = _colorEstado(estado);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _mostrarDetallePedido(pedido),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: _fondoEstado(estado),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(pedido['icono'] as IconData, color: color, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pedido['prenda'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                              color: textDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            pedido['taller'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: textGrey),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _buildEstadoChip(estado),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: _progreso(estado),
                    minHeight: 5,
                    backgroundColor: const Color(0xFFF1F5F9),
                    valueColor: AlwaysStoppedAnimation(color),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.event_outlined, size: 14, color: textGrey),
                    const SizedBox(width: 5),
                    Text(
                      _formatearFecha(fecha),
                      style: const TextStyle(fontSize: 11.5, color: textGrey),
                    ),
                    const Spacer(),
                    Text(
                      _textoDias(fecha),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _diasRestantes(fecha) <= 2 ? const Color(0xFFB45309) : textDark,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEstadoChip(String estado) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: _fondoEstado(estado),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        estado,
        style: TextStyle(
          color: _colorEstado(estado),
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildEmptyOrders() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          const Icon(Icons.checkroom_outlined, size: 40, color: textGrey),
          const SizedBox(height: 10),
          const Text(
            'Aún no tienes pedidos en curso',
            style: TextStyle(fontWeight: FontWeight.bold, color: textDark),
          ),
          const SizedBox(height: 4),
          const Text(
            'Encuentra un sastre y crea tu primera prenda a medida.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: textGrey),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => _navegar(_tabMapa),
            style: FilledButton.styleFrom(backgroundColor: primaryGreen),
            child: const Text('Buscar taller'),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // TUS SASTRES
  // ==========================================
  Widget _buildTailorCard(Map<String, dynamic> taller) {
    final nombre = taller['nombre'] as String;

    return Container(
      width: 140,
      margin: const EdgeInsets.only(right: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _mostrarOpcionesTaller(taller),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _buildTallerAvatar(nombre, 40),
                    const Spacer(),
                    const Icon(Icons.star_rounded, color: gold, size: 16),
                    const SizedBox(width: 2),
                    Text(
                      '${taller['rating']}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: textDark,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  nombre,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.2,
                    fontWeight: FontWeight.bold,
                    color: textDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  taller['especialidad'] as String,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: textGrey),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTallerAvatar(String nombre, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: lightGreen,
        shape: BoxShape.circle,
        border: Border.all(color: primaryGreen.withValues(alpha: 0.15), width: 1.5),
      ),
      child: Center(
        child: Text(
          _iniciales(nombre),
          style: TextStyle(
            fontFamily: 'Georgia',
            color: primaryGreen,
            fontWeight: FontWeight.bold,
            fontSize: size * 0.36,
          ),
        ),
      ),
    );
  }

  // ==========================================
  // BANNER: EXPLORAR MAPA
  // ==========================================
  Widget _buildBannerMapa() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _navegar(_tabMapa),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFFFDF6EE),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: gold.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: gold.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.map_outlined, color: Color(0xFF8B5E34), size: 24),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '¿Buscas un nuevo taller?',
                      style: TextStyle(
                        color: textDark,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Explora el mapa y encuentra sastres expertos cerca de ti.',
                      style: TextStyle(color: textGrey, fontSize: 12, height: 1.3),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Color(0xFF8B5E34)),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // CONSEJO DEL DÍA
  // ==========================================
  Widget _buildConsejo() {
    final consejo = _consejos[DateTime.now().day % _consejos.length];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lightbulb_outline, color: accentGreen, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Consejo del día',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: textDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  consejo,
                  style: const TextStyle(fontSize: 12.5, color: textGrey, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // HOJAS INFERIORES (BOTTOM SHEETS)
  // ==========================================

  Widget _sheetHandle() {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: borderColor,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }

  void _mostrarNotificaciones() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sheetHandle(),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Notificaciones',
                        style: TextStyle(
                          fontFamily: 'Georgia',
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: textDark,
                        ),
                      ),
                    ),
                    if (_notificacionesSinLeer > 0)
                      TextButton(
                        onPressed: () {
                          setState(() {
                            for (final n in _notificaciones) {
                              n['leida'] = true;
                            }
                          });
                          Navigator.pop(sheetContext);
                        },
                        style: TextButton.styleFrom(foregroundColor: primaryGreen),
                        child: const Text('Marcar todas como leídas'),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                ..._notificaciones.map((n) {
                  final leida = n['leida'] as bool;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: leida ? Colors.white : lightGreen.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: leida ? borderColor : Colors.transparent),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(n['icono'] as IconData, color: primaryGreen, size: 22),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                n['titulo'] as String,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: leida ? FontWeight.w600 : FontWeight.bold,
                                  color: textDark,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                n['detalle'] as String,
                                style: const TextStyle(fontSize: 12, color: textGrey, height: 1.3),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          n['hace'] as String,
                          style: const TextStyle(fontSize: 10.5, color: textGrey),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  void _mostrarDetallePedido(Map<String, dynamic> pedido) {
    final estado = pedido['estado'] as String;
    final etapaActual = _etapas.indexOf(estado);
    final fecha = pedido['fechaEntrega'] as DateTime;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sheetHandle(),
                Row(
                  children: [
                    Text(
                      pedido['id'] as String,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: textGrey,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const Spacer(),
                    _buildEstadoChip(estado),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  pedido['prenda'] as String,
                  style: const TextStyle(
                    fontFamily: 'Georgia',
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  pedido['tipo'] as String,
                  style: const TextStyle(fontSize: 13, color: textGrey),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      _detalleFila(Icons.storefront_outlined, 'Taller', pedido['taller'] as String),
                      const SizedBox(height: 10),
                      _detalleFila(Icons.event_outlined, 'Entrega estimada',
                          '${_formatearFecha(fecha)} · ${_textoDias(fecha)}'),
                      const SizedBox(height: 10),
                      _detalleFila(Icons.payments_outlined, 'Costo', pedido['costo'] as String),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Seguimiento',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: textDark,
                  ),
                ),
                const SizedBox(height: 12),
                ...List.generate(_etapas.length, (i) {
                  final completada = i <= etapaActual;
                  final esActual = i == etapaActual;
                  final esUltima = i == _etapas.length - 1;
                  return IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Column(
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: completada ? primaryGreen : Colors.white,
                                border: Border.all(
                                  color: completada ? primaryGreen : borderColor,
                                  width: 2,
                                ),
                              ),
                              child: completada
                                  ? const Icon(Icons.check, size: 13, color: Colors.white)
                                  : null,
                            ),
                            if (!esUltima)
                              Expanded(
                                child: Container(
                                  width: 2,
                                  color: i < etapaActual ? primaryGreen : borderColor,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(bottom: esUltima ? 0 : 18, top: 2),
                            child: Text(
                              _etapas[i],
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: esActual ? FontWeight.bold : FontWeight.w500,
                                color: completada ? textDark : textGrey,
                              ),
                            ),
                          ),
                        ),
                        if (esActual)
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Text(
                              'Etapa actual',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: accentGreen,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _navegar(_tabChat);
                        },
                        icon: const Icon(Icons.chat_bubble_outline, size: 18),
                        label: const Text('Escribir al taller'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: primaryGreen,
                          side: const BorderSide(color: primaryGreen),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _navegar(_tabPedidos);
                        },
                        icon: const Icon(Icons.receipt_long_outlined, size: 18),
                        label: const Text('Mis pedidos'),
                        style: FilledButton.styleFrom(
                          backgroundColor: primaryGreen,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _detalleFila(IconData icono, String etiqueta, String valor) {
    return Row(
      children: [
        Icon(icono, size: 18, color: textGrey),
        const SizedBox(width: 10),
        Text(etiqueta, style: const TextStyle(fontSize: 12.5, color: textGrey)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            valor,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: textDark,
            ),
          ),
        ),
      ],
    );
  }

  void _mostrarOpcionesTaller(Map<String, dynamic> taller) {
    final nombre = taller['nombre'] as String;
    final pedidosConTaller = taller['pedidos'] as int;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _sheetHandle(),
                _buildTallerAvatar(nombre, 64),
                const SizedBox(height: 12),
                Text(
                  nombre,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Georgia',
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: textDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  taller['especialidad'] as String,
                  style: const TextStyle(fontSize: 13, color: textGrey),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.star_rounded, color: gold, size: 18),
                    const SizedBox(width: 3),
                    Text(
                      '${taller['rating']}',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: textDark),
                    ),
                    const SizedBox(width: 16),
                    const Icon(Icons.receipt_long_outlined, color: textGrey, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      '$pedidosConTaller ${pedidosConTaller == 1 ? 'pedido' : 'pedidos'} contigo',
                      style: const TextStyle(fontSize: 12.5, color: textGrey),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _opcionSheet(
                  icono: Icons.chat_bubble_outline,
                  texto: 'Enviar mensaje',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _navegar(_tabChat);
                  },
                ),
                _opcionSheet(
                  icono: Icons.location_on_outlined,
                  texto: 'Ver en el mapa',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _navegar(_tabMapa);
                  },
                ),
                _opcionSheet(
                  icono: Icons.history,
                  texto: 'Ver pedidos con este taller',
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _navegar(_tabPedidos);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _opcionSheet({
    required IconData icono,
    required String texto,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: lightGreen,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icono, color: primaryGreen, size: 20),
      ),
      title: Text(
        texto,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textDark),
      ),
      trailing: const Icon(Icons.chevron_right, color: textGrey),
    );
  }
}
