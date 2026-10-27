import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/app_colors.dart';

class AdminFinancesView extends StatefulWidget {
  final String tallerId;

  const AdminFinancesView({super.key, required this.tallerId});

  @override
  State<AdminFinancesView> createState() => _AdminFinancesViewState();
}

class _AdminFinancesViewState extends State<AdminFinancesView>
    with SingleTickerProviderStateMixin {
  final _supabase = Supabase.instance.client;

  late TabController _tabController;

  List<Map<String, dynamic>> _pagos = [];
  List<Map<String, dynamic>> _egresos = [];
  bool _isLoadingPagos = true;
  bool _isLoadingEgresos = true;

  double get _totalIngresos =>
      _pagos.fold(0.0, (s, p) => s + ((p['monto'] as num?)?.toDouble() ?? 0));

  double get _totalEgresos =>
      _egresos.fold(0.0, (s, e) => s + ((e['monto'] as num?)?.toDouble() ?? 0));

  double get _balance => _totalIngresos - _totalEgresos;

  // ── Formulario de nuevo egreso ──
  final _formKey = GlobalKey<FormState>();
  final _conceptoCtrl = TextEditingController();
  final _montoCtrl = TextEditingController();
  bool _savingEgreso = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadPagos();
    _loadEgresos();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _conceptoCtrl.dispose();
    _montoCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPagos() async {
    setState(() => _isLoadingPagos = true);
    try {
      final data = await _supabase
          .from('pagos')
          .select('id, monto, concepto, created_at')
          .eq('taller_id', widget.tallerId)
          .order('created_at', ascending: false);
      if (mounted) {
        setState(() => _pagos = List<Map<String, dynamic>>.from(data as List));
      }
    } catch (_) {
      if (mounted) setState(() => _pagos = []);
    } finally {
      if (mounted) setState(() => _isLoadingPagos = false);
    }
  }

  Future<void> _loadEgresos() async {
    setState(() => _isLoadingEgresos = true);
    try {
      final data = await _supabase
          .from('egresos')
          .select('id, monto, concepto, created_at')
          .eq('taller_id', widget.tallerId)
          .order('created_at', ascending: false);
      if (mounted) {
        setState(() => _egresos = List<Map<String, dynamic>>.from(data as List));
      }
    } catch (_) {
      if (mounted) setState(() => _egresos = []);
    } finally {
      if (mounted) setState(() => _isLoadingEgresos = false);
    }
  }

  void _showAddEgresoModal() {
    _conceptoCtrl.clear();
    _montoCtrl.clear();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 24,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Registrar Gasto',
                    style: TextStyle(
                      fontFamily: 'Georgia',
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textDark,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close, color: AppColors.textGrey),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _conceptoCtrl,
                decoration: _inputDecoration('Concepto (ej: Hilos, Agujas...)'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Ingresa el concepto' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _montoCtrl,
                keyboardType: TextInputType.number,
                decoration: _inputDecoration('Monto'),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Ingresa el monto';
                  if (double.tryParse(v.trim()) == null) return 'Monto inválido';
                  return null;
                },
              ),
              const SizedBox(height: 20),
              StatefulBuilder(
                builder: (ctx2, setModalState) => SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _savingEgreso
                        ? null
                        : () async {
                            if (!_formKey.currentState!.validate()) return;
                            setModalState(() => _savingEgreso = true);
                            final messenger = ScaffoldMessenger.of(context);
                            final nav = Navigator.of(context);
                            try {
                              await _supabase.from('egresos').insert({
                                'taller_id': widget.tallerId,
                                'concepto': _conceptoCtrl.text.trim(),
                                'monto': double.parse(_montoCtrl.text.trim()),
                              });
                              nav.pop();
                              await _loadEgresos();
                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text('Gasto registrado correctamente.'),
                                  backgroundColor: AppColors.primaryGreen,
                                ),
                              );
                            } catch (e) {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text('Error: $e'),
                                  backgroundColor: AppColors.danger,
                                ),
                              );
                            } finally {
                              setModalState(() => _savingEgreso = false);
                            }
                          },
                    child: _savingEgreso
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Guardar Gasto',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 13.5, color: AppColors.textGrey),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.borderColor, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primaryGreen, width: 1.5),
        ),
      );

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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Encabezado + Balance Hero Card
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Finanzas',
                        style: TextStyle(
                          fontFamily: 'Georgia',
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          _loadPagos();
                          _loadEgresos();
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
                            Icons.refresh,
                            color: AppColors.primaryGreen,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Tarjeta Hero de Balance General (Radio 24 + Degradado corporativo)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.primaryGreen, AppColors.accentGreen],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primaryGreen.withValues(alpha: 0.25),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Balance General',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _formatCurrency(_balance),
                          style: TextStyle(
                            fontFamily: 'Georgia',
                            color: _balance >= 0 ? Colors.white : const Color(0xFFFCA5A5),
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            _BalancePill(
                              label: 'Ingresos',
                              value: _formatCurrency(_totalIngresos),
                              icon: Icons.arrow_upward,
                              color: const Color(0xFF4ADE80),
                            ),
                            const SizedBox(width: 12),
                            _BalancePill(
                              label: 'Gastos',
                              value: _formatCurrency(_totalEgresos),
                              icon: Icons.arrow_downward,
                              color: const Color(0xFFFCA5A5),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // TabBar con estética del sistema
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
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
              child: TabBar(
                controller: _tabController,
                labelColor: AppColors.primaryGreen,
                unselectedLabelColor: AppColors.textGrey,
                indicator: BoxDecoration(
                  color: AppColors.lightGreen,
                  borderRadius: BorderRadius.circular(12),
                ),
                labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                unselectedLabelStyle: const TextStyle(fontSize: 13.5),
                dividerColor: Colors.transparent,
                tabs: const [
                  Tab(text: 'Ingresos'),
                  Tab(text: 'Gastos'),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // TabBarView
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Ingresos
                  _isLoadingPagos
                      ? const Center(
                          child: CircularProgressIndicator(color: AppColors.primaryGreen),
                        )
                      : _buildList(
                          items: _pagos,
                          emptyText: 'Sin ingresos registrados',
                          icon: Icons.arrow_upward,
                          color: AppColors.primaryGreen,
                          bgColor: AppColors.lightGreen,
                        ),

                  // Gastos
                  _isLoadingEgresos
                      ? const Center(
                          child: CircularProgressIndicator(color: AppColors.primaryGreen),
                        )
                      : _buildList(
                          items: _egresos,
                          emptyText: 'Sin gastos registrados',
                          icon: Icons.arrow_downward,
                          color: AppColors.warning,
                          bgColor: AppColors.warning.withValues(alpha: 0.1),
                        ),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddEgresoModal,
        backgroundColor: AppColors.primaryGreen,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        icon: const Icon(Icons.remove_circle_outline, color: Colors.white),
        label: const Text(
          'Registrar Gasto',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }

  Widget _buildList({
    required List<Map<String, dynamic>> items,
    required String emptyText,
    required IconData icon,
    required Color color,
    required Color bgColor,
  }) {
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox_outlined, size: 56, color: AppColors.borderColor),
            const SizedBox(height: 12),
            Text(
              emptyText,
              style: const TextStyle(color: AppColors.textGrey, fontSize: 14),
            ),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final item = items[i];
        final monto = (item['monto'] as num?)?.toDouble() ?? 0;
        final concepto = item['concepto'] as String? ?? 'Sin concepto';
        final fecha = (item['created_at'] as String? ?? '').substring(0, 10);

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
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: bgColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      concepto,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      fecha,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textGrey,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                _formatCurrency(monto),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: color,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BalancePill extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _BalancePill({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                    ),
                  ),
                  Text(
                    value,
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
