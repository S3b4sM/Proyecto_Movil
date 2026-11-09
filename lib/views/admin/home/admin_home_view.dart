import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/app_colors.dart';
import '../../../core/app_error.dart';
import '../../../core/formatos.dart';
import '../../../models/resumen_financiero.dart';
import '../../tailor/tailor_profile_view.dart';

class AdminHomeView extends StatefulWidget {
  final String tallerId;
  final ValueChanged<int>? onNavigate;

  const AdminHomeView({super.key, required this.tallerId, this.onNavigate});

  @override
  State<AdminHomeView> createState() => _AdminHomeViewState();
}

class _AdminHomeViewState extends State<AdminHomeView> {
  final _supabase = Supabase.instance.client;
  bool _isLoading = true;
  String? _error;
  RealtimeChannel? _canal;
  DateTime _mes = DateTime(DateTime.now().year, DateTime.now().month);
  ResumenFinanciero _resumen = const ResumenFinanciero();
  ResumenFinanciero _anterior = const ResumenFinanciero();
  int _carga = 0;
  String _nombreTaller = '';
  String _nombreAdmin = 'Administrador';

  @override
  void initState() {
    super.initState();
    _loadDashboard();
    _canal = _supabase
        .channel('resumen-admin-${widget.tallerId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'ingresos',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'taller_id',
            value: widget.tallerId,
          ),
          callback: (_) => _loadDashboard(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'egresos',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'taller_id',
            value: widget.tallerId,
          ),
          callback: (_) => _loadDashboard(),
        )
        .subscribe();
  }

  @override
  void dispose() {
    if (_canal != null) unawaited(_supabase.removeChannel(_canal!));
    super.dispose();
  }

  String _saludo() {
    final hora = DateTime.now().hour;
    if (hora < 12) return 'Buenos días';
    if (hora < 18) return 'Buenas tardes';
    return 'Buenas noches';
  }

  Future<void> _loadDashboard() async {
    if (!mounted) return;
    final carga = ++_carga;
    final mes = _mes;
    setState(() {
      _isLoading = true;
      _error = null;
    });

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

      if (widget.tallerId.isNotEmpty) {
        final taller = await _supabase
            .from('talleres')
            .select('name')
            .eq('id', widget.tallerId)
            .maybeSingle();
        _nombreTaller = taller?['name'] ?? '';
      }

      final resumenes = await Future.wait([
        _consultarMes(mes),
        _consultarMes(DateTime(mes.year, mes.month - 1)),
      ]);
      if (!mounted || carga != _carga) return;
      _resumen = resumenes[0];
      _anterior = resumenes[1];
    } catch (e) {
      if (carga == _carga) _error = mensajeDeError(e);
    } finally {
      if (mounted && carga == _carga) setState(() => _isLoading = false);
    }
  }

  Future<ResumenFinanciero> _consultarMes(DateTime mes) async {
    final siguiente = DateTime(mes.year, mes.month + 1);
    Future<List<Map<String, dynamic>>> consultar(
      String tabla,
      String columna,
    ) async {
      final filas = <Map<String, dynamic>>[];
      final inicio = columna == 'fecha'
          ? '${mes.year}-${mes.month.toString().padLeft(2, '0')}-01'
          : ResumenFinanciero.inicioMesUtc(mes).toIso8601String();
      final fin = columna == 'fecha'
          ? '${siguiente.year}-${siguiente.month.toString().padLeft(2, '0')}-01'
          : ResumenFinanciero.inicioMesUtc(siguiente).toIso8601String();
      for (var offset = 0; ; offset += 500) {
        final pagina = await _supabase
            .from(tabla)
            .select('id,monto')
            .eq('taller_id', widget.tallerId)
            .gte(columna, inicio)
            .lt(columna, fin)
            .order('id')
            .range(offset, offset + 499);
        filas.addAll(pagina);
        if (pagina.length < 500) return filas;
      }
    }

    final datos = await Future.wait([
      consultar('ingresos', 'created_at'),
      consultar('egresos', 'fecha'),
    ]);
    double total(List<Map<String, dynamic>> filas) => filas.fold(
      0.0,
      (suma, fila) => suma + (fila['monto'] as num).toDouble(),
    );
    return ResumenFinanciero(
      ingresos: total(datos[0]),
      gastos: total(datos[1]),
      terminados: datos[0].length,
    );
  }

  void _cambiarMes(int diferencia) {
    setState(() => _mes = DateTime(_mes.year, _mes.month + diferencia));
    _loadDashboard();
  }

  String get _nombreMes {
    const meses = [
      'Enero',
      'Febrero',
      'Marzo',
      'Abril',
      'Mayo',
      'Junio',
      'Julio',
      'Agosto',
      'Septiembre',
      'Octubre',
      'Noviembre',
      'Diciembre',
    ];
    return '${meses[_mes.month - 1]} ${_mes.year}';
  }

  Widget _paneles() {
    Widget tarjeta(
      String titulo,
      String valor,
      double actual,
      double anterior,
      IconData icono, {
      bool gasto = false,
    }) {
      final favorable = gasto ? actual < anterior : actual > anterior;
      return _KpiCard(
        icon: icono,
        label: titulo,
        value: _error == null ? valor : 'No disponible',
        comparison: _error == null
            ? ResumenFinanciero.comparacion(actual, anterior)
            : 'No se pudo cargar',
        comparisonColor: anterior == 0 || actual == anterior
            ? AppColors.textGrey
            : favorable
            ? AppColors.success
            : AppColors.warning,
        iconColor: gasto ? AppColors.warning : AppColors.primaryGreen,
        iconBg: gasto ? AppColors.warningLight : AppColors.lightGreen,
      );
    }

    final tarjetas = [
      tarjeta(
        'Ingresos del mes',
        moneda(_resumen.ingresos),
        _resumen.ingresos,
        _anterior.ingresos,
        Icons.trending_up,
      ),
      tarjeta(
        'Gastos del mes',
        moneda(_resumen.gastos),
        _resumen.gastos,
        _anterior.gastos,
        Icons.trending_down,
        gasto: true,
      ),
      tarjeta(
        'Balance del mes',
        moneda(_resumen.balance),
        _resumen.balance,
        _anterior.balance,
        Icons.account_balance_wallet_outlined,
      ),
      tarjeta(
        'Pedidos terminados',
        '${_resumen.terminados}',
        _resumen.terminados.toDouble(),
        _anterior.terminados.toDouble(),
        Icons.task_alt,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columnas = constraints.maxWidth >= 700
            ? 4
            : constraints.maxWidth < 320
            ? 1
            : 2;
        final ancho = (constraints.maxWidth - (columnas - 1) * 12) / columnas;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final tarjeta in tarjetas)
              SizedBox(width: ancho, child: tarjeta),
          ],
        );
      },
    );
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  children: [
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: AppColors.danger),
                        ),
                      ),
                    // Saludo / Header alineado con el estilo del Cliente
                    Row(
                      children: [
                        // Avatar circular con degradado corporativo
                        GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => TailorProfileView(
                                  tallerId: widget.tallerId,
                                ),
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
                                builder: (_) => TailorProfileView(
                                  tallerId: widget.tallerId,
                                ),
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
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.borderColor),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Mes anterior',
                            onPressed: () => _cambiarMes(-1),
                            icon: const Icon(
                              Icons.chevron_left,
                              color: AppColors.primaryGreen,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              _nombreMes,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Mes siguiente',
                            onPressed: () => _cambiarMes(1),
                            icon: const Icon(
                              Icons.chevron_right,
                              color: AppColors.primaryGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _paneles(),
                    const SizedBox(height: 10),
                    const Text(
                      'Balance = ingresos − gastos. Pedidos contados al registrar su ingreso. '
                      'Comparación con el mes anterior completo; el mes actual puede estar en curso.',
                      style: TextStyle(fontSize: 11, color: AppColors.textGrey),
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
                                    content: Text(
                                      'Ve a la pestaña Pedidos para crear uno nuevo.',
                                    ),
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
                                    content: Text(
                                      'Ve a la pestaña Finanzas para registrar gastos.',
                                    ),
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
  final String label, value, comparison;
  final Color iconColor, iconBg, comparisonColor;

  const _KpiCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.comparison,
    required this.comparisonColor,
    required this.iconColor,
    required this.iconBg,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.borderColor),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.03),
          blurRadius: 10,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: iconColor, size: 22),
        ),
        const SizedBox(height: 12),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 30,
          width: double.infinity,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontFamily: 'Georgia',
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          comparison,
          style: TextStyle(fontSize: 11, height: 1.4, color: comparisonColor),
        ),
      ],
    ),
  );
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
