import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/app_colors.dart';
import '../../tailor/tailor_profile_view.dart';

class AdminHomeView extends StatefulWidget {
  final String tallerId;
  final ValueChanged<int>? onNavigate;

  const AdminHomeView({
    super.key,
    required this.tallerId,
    this.onNavigate,
  });

  @override
  State<AdminHomeView> createState() => _AdminHomeViewState();
}

class _AdminHomeViewState extends State<AdminHomeView> {
  final _supabase = Supabase.instance.client;
  bool _isLoading = true;
  double _totalIngresos = 0;
  int _pedidosActivos = 0;
  int _tareasPendientes = 0;
  String _nombreTaller = '';
  String _nombreAdmin = 'Administrador';

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  String _saludo() {
    final hora = DateTime.now().hour;
    if (hora < 12) return 'Buenos días';
    if (hora < 18) return 'Buenas tardes';
    return 'Buenas noches';
  }

  Future<void> _loadDashboard() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final user = _supabase.auth.currentUser;
      if (user != null) {
        final profile = await _supabase
            .from('profiles')
            .select('full_name')
            .eq('id', user.id)
            .maybeSingle();
        if (profile != null && profile['full_name'] != null) {
          _nombreAdmin = profile['full_name'] as String;
        }
      }

      final now = DateTime.now();
      final firstDay = DateTime(now.year, now.month, 1).toIso8601String();
      final lastDay =
          DateTime(now.year, now.month + 1, 0, 23, 59, 59).toIso8601String();

      if (widget.tallerId.isNotEmpty) {
        final taller = await _supabase
            .from('talleres')
            .select('nombre')
            .eq('id', widget.tallerId)
            .maybeSingle();
        _nombreTaller = taller?['nombre'] ?? '';
      }

      final pagos = await _supabase
          .from('pagos')
          .select('monto')
          .eq('taller_id', widget.tallerId)
          .gte('created_at', firstDay)
          .lte('created_at', lastDay);

      _totalIngresos = (pagos as List)
          .fold(0.0, (sum, p) => sum + ((p['monto'] as num?)?.toDouble() ?? 0));

      final activos = await _supabase
          .from('pedidos')
          .select('id')
          .eq('taller_id', widget.tallerId)
          .inFilter('estado', ['pendiente', 'en_proceso']);
      _pedidosActivos = (activos as List).length;

      final pendientes = await _supabase
          .from('pedidos')
          .select('id')
          .eq('taller_id', widget.tallerId)
          .eq('estado', 'pendiente');
      _tareasPendientes = (pendientes as List).length;
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatCurrency(double amount) {
    final integerPart = amount.toStringAsFixed(0);
    final reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    return '\$${integerPart.replaceAllMapped(reg, (m) => '${m[1]}.')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgColor,
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primaryGreen),
              )
            : RefreshIndicator(
                color: AppColors.primaryGreen,
                onRefresh: _loadDashboard,
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  children: [
                    // Saludo / Header alineado con el estilo del Cliente
                    Row(
                      children: [
                        // Avatar circular con degradado corporativo
                        GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    TailorProfileView(tallerId: widget.tallerId),
                              ),
                            );
                          },
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [
                                  AppColors.primaryGreen,
                                  AppColors.accentGreen,
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              border: Border.all(
                                color: AppColors.gold,
                                width: 2,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                _nombreAdmin.isNotEmpty
                                    ? _nombreAdmin[0].toUpperCase()
                                    : 'A',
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
                                '${_saludo()}, $_nombreAdmin',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textGrey,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _nombreTaller.isNotEmpty
                                    ? _nombreTaller
                                    : 'Panel de Taller',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Georgia',
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Botón de Perfil / Ajustes
                        GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    TailorProfileView(tallerId: widget.tallerId),
                              ),
                            );
                          },
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.borderColor,
                                width: 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.03),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.storefront_outlined,
                              color: AppColors.primaryGreen,
                              size: 22,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Título de Sección KPIs
                    const Text(
                      'Resumen del mes',
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Tarjeta Principal de Ingresos
                    _KpiCard(
                      icon: Icons.attach_money,
                      label: 'Ingresos del mes',
                      value: _formatCurrency(_totalIngresos),
                      iconColor: AppColors.primaryGreen,
                      iconBg: AppColors.lightGreen,
                    ),
                    const SizedBox(height: 12),

                    // Fila de Tarjetas Secundarias
                    Row(
                      children: [
                        Expanded(
                          child: _KpiCard(
                            icon: Icons.assignment_turned_in_outlined,
                            label: 'Pedidos activos',
                            value: '$_pedidosActivos',
                            iconColor: AppColors.accentGreen,
                            iconBg: AppColors.lightGreen,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _KpiCard(
                            icon: Icons.pending_actions,
                            label: 'Pendientes',
                            value: '$_tareasPendientes',
                            iconColor: AppColors.warning,
                            iconBg: AppColors.warning.withValues(alpha: 0.1),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),

                    // Título de Acciones Rápidas
                    const Text(
                      'Acciones rápidas',
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: _ActionButton(
                            icon: Icons.add_circle_outline,
                            label: 'Nuevo Pedido',
                            color: AppColors.primaryGreen,
                            onTap: () {
                              if (widget.onNavigate != null) {
                                widget.onNavigate!(1); // Pestaña Pedidos
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Ve a la pestaña Pedidos para crear uno nuevo.'),
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _ActionButton(
                            icon: Icons.remove_circle_outline,
                            label: 'Registrar Gasto',
                            color: AppColors.accentGreen,
                            onTap: () {
                              if (widget.onNavigate != null) {
                                widget.onNavigate!(2); // Pestaña Finanzas
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Ve a la pestaña Finanzas para registrar gastos.'),
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color iconColor;
  final Color iconBg;

  const _KpiCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.iconColor,
    required this.iconBg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.borderColor,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: iconBg,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textGrey,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.25),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white, size: 26),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
