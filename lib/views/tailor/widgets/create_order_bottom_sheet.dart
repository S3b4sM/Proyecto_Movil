import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CreateOrderBottomSheet extends StatefulWidget {
  final String tallerId;
  final VoidCallback onOrderCreated;

  const CreateOrderBottomSheet({
    super.key,
    required this.tallerId,
    required this.onOrderCreated,
  });

  @override
  State<CreateOrderBottomSheet> createState() => _CreateOrderBottomSheetState();
}

class _CreateOrderBottomSheetState extends State<CreateOrderBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final SupabaseClient _supabase = Supabase.instance.client;

  String? _selectedClienteId;
  String? _selectedPrendaId;
  DateTime? _fechaEntrega;
  final TextEditingController _observacionesController = TextEditingController();

  List<Map<String, dynamic>> _clientes = [];
  List<Map<String, dynamic>> _prendas = [];
  bool _isLoadingData = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadClientesYPrendas();
  }

  @override
  void dispose() {
    _observacionesController.dispose();
    super.dispose();
  }

  Future<void> _loadClientesYPrendas() async {
    try {
      // 1. Cargar clientes vinculados o registrados en la plataforma
      try {
        final clientesRes = await _supabase
            .from('profiles')
            .select('id, nombre_completo');
        _clientes = List<Map<String, dynamic>>.from(clientesRes);
      } catch (_) {
        final clientesRes = await _supabase
            .from('profiles')
            .select('id, full_name');
        _clientes = List<Map<String, dynamic>>.from(clientesRes).map((c) {
          return {
            'id': c['id'],
            'nombre_completo': c['full_name'] ?? 'Sin nombre',
          };
        }).toList();
      }

      // 2. Cargar prendas/servicios del catálogo del taller
      try {
        final prendasRes = await _supabase
            .from('catalogo_prendas')
            .select('id, nombre, precio')
            .eq('taller_id', widget.tallerId);
        _prendas = List<Map<String, dynamic>>.from(prendasRes);
      } catch (_) {
        _prendas = [];
      }

      // Opciones de prueba si aún no hay datos en la base de datos
      if (_clientes.isEmpty) {
        _clientes = [
          {'id': 'cliente-demo-1', 'nombre_completo': 'Carlos Mendoza (Demo)'},
          {'id': 'cliente-demo-2', 'nombre_completo': 'Mariana Silva (Demo)'},
        ];
      }
      if (_prendas.isEmpty) {
        _prendas = [
          {'id': 'prenda-demo-1', 'nombre': 'Traje a Medida (2 piezas)', 'precio': 350000},
          {'id': 'prenda-demo-2', 'nombre': 'Camisa Clásica de Lino', 'precio': 120000},
          {'id': 'prenda-demo-3', 'nombre': 'Ajuste de Cintura y Entalle', 'precio': 45000},
        ];
      }

      if (mounted) {
        setState(() {
          _isLoadingData = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingData = false);
      }
    }
  }

  Future<void> _guardarPedido() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedClienteId == null || _selectedPrendaId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Seleccione cliente y prenda/servicio')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      await _supabase.from('pedidos').insert({
        'taller_id': widget.tallerId,
        'cliente_id': _selectedClienteId,
        'prenda_id': _selectedPrendaId,
        'estado': 'Pendiente',
        'fecha_entrega': _fechaEntrega?.toIso8601String(),
        'observaciones': _observacionesController.text.trim(),
        'created_at': DateTime.now().toIso8601String(),
      });

      if (mounted) {
        Navigator.pop(context);
        widget.onOrderCreated();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('¡Pedido creado exitosamente!'),
            backgroundColor: Color(0xFF1A4331),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al crear el pedido: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        top: 24,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: _isLoadingData
          ? const SizedBox(
              height: 200,
              child: Center(
                child: CircularProgressIndicator(color: Color(0xFF1A4331)),
              ),
            )
          : Form(
              key: _formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Nuevo Pedido',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1A4331),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Selector de Cliente
                    DropdownButtonFormField<String>(
                      initialValue: _selectedClienteId,
                      decoration: _inputDecoration('Cliente', Icons.person_outline),
                      items: _clientes.map((c) {
                        return DropdownMenuItem<String>(
                          value: c['id'] as String?,
                          child: Text(c['nombre_completo'] ?? 'Sin nombre'),
                        );
                      }).toList(),
                      onChanged: (val) => setState(() => _selectedClienteId = val),
                      validator: (val) => val == null ? 'Seleccione un cliente' : null,
                    ),
                    const SizedBox(height: 14),

                    // Selector de Prenda / Servicio
                    DropdownButtonFormField<String>(
                      initialValue: _selectedPrendaId,
                      decoration: _inputDecoration('Prenda o Servicio', Icons.checkroom_outlined),
                      items: _prendas.map((p) {
                        return DropdownMenuItem<String>(
                          value: p['id'] as String?,
                          child: Text('${p['nombre']} (\$${p['precio'] ?? 0})'),
                        );
                      }).toList(),
                      onChanged: (val) => setState(() => _selectedPrendaId = val),
                      validator: (val) => val == null ? 'Seleccione una prenda' : null,
                    ),
                    const SizedBox(height: 14),

                    // Selector de Fecha de Entrega
                    ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.grey.shade300),
                      ),
                      leading: const Icon(Icons.calendar_today, color: Color(0xFF1A4331)),
                      title: Text(
                        _fechaEntrega == null
                            ? 'Seleccionar fecha de entrega'
                            : 'Entrega: ${_fechaEntrega!.day}/${_fechaEntrega!.month}/${_fechaEntrega!.year}',
                        style: TextStyle(
                          color: _fechaEntrega == null ? Colors.grey.shade600 : Colors.black87,
                          fontSize: 14,
                        ),
                      ),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now().add(const Duration(days: 3)),
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (picked != null) {
                          setState(() => _fechaEntrega = picked);
                        }
                      },
                    ),
                    const SizedBox(height: 14),

                    // Observaciones
                    TextFormField(
                      controller: _observacionesController,
                      maxLines: 3,
                      decoration: _inputDecoration('Notas / Detalle de ajustes', Icons.notes),
                    ),
                    const SizedBox(height: 24),

                    // Botón Crear Pedido
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _guardarPedido,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1A4331),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                              )
                            : const Text(
                                'Guardar Pedido',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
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

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: const Color(0xFF1A4331)),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF1A4331), width: 2),
      ),
    );
  }
}
