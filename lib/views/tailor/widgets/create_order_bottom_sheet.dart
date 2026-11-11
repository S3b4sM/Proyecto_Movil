import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/formatos.dart';
import '../../../services/taller_service.dart';
import '../../../shared/widgets/formulario_widgets.dart';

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

  /// Días mínimos de anticipación del taller (bloquean el calendario).
  int _diasAnticipacion = 0;

  @override
  void initState() {
    super.initState();
    _loadClientesYPrendas();
    TallerService().diasAnticipacion(widget.tallerId).then((dias) {
      if (mounted) setState(() => _diasAnticipacion = dias);
    });
  }

  @override
  void dispose() {
    _observacionesController.dispose();
    super.dispose();
  }

  Future<void> _loadClientesYPrendas() async {
    try {
      // 1. Cargar los clientes del taller
      final clientesRes = await _supabase
          .from('clientes')
          .select('id, nombre_completo')
          .eq('taller_id', widget.tallerId)
          .order('nombre_completo', ascending: true);
      _clientes = List<Map<String, dynamic>>.from(clientesRes);

      // 2. Cargar prendas/servicios del catálogo del taller
      final prendasRes = await _supabase
          .from('catalogo_prendas')
          .select('id, nombre, precio_base')
          .eq('taller_id', widget.tallerId)
          .order('nombre', ascending: true);
      _prendas = List<Map<String, dynamic>>.from(prendasRes);

      if (mounted) {
        setState(() {
          _isLoadingData = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingData = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cargar clientes y prendas: $e')),
        );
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
      final prenda = _prendas.firstWhere((p) => p['id'] == _selectedPrendaId);
      final observaciones = _observacionesController.text.trim();

      await _supabase.from('pedidos').insert({
        'taller_id': widget.tallerId,
        'cliente_id': _selectedClienteId,
        'prenda_id': _selectedPrendaId,
        'precio_total': prenda['precio_base'] ?? 0,
        // La columna es de tipo date: solo yyyy-MM-dd
        'fecha_entrega': _fechaEntrega?.toIso8601String().split('T').first,
        'observaciones': observaciones.isEmpty ? null : observaciones,
      });

      if (mounted) {
        Navigator.pop(context);
        widget.onOrderCreated();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('¡Pedido creado exitosamente!'),
            backgroundColor: Color(0xFF314C3B),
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
                child: CircularProgressIndicator(color: Color(0xFF314C3B)),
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
                            color: Color(0xFF314C3B),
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
                          child: Text('${p['nombre']} (\$${p['precio_base'] ?? 0})'),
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
                      leading: const Icon(Icons.calendar_today, color: Color(0xFF314C3B)),
                      title: Text(
                        _fechaEntrega == null
                            ? 'Seleccionar fecha de entrega'
                            : 'Entrega: ${_fechaEntrega!.day}/${_fechaEntrega!.month}/${_fechaEntrega!.year}',
                        style: TextStyle(
                          color: _fechaEntrega == null ? Colors.grey.shade600 : Colors.black87,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: _diasAnticipacion == 0
                          ? null
                          : Text(
                              '${textoAnticipacion(_diasAnticipacion)}: desde el '
                              '${fechaCorta(primeraFechaEntrega(_diasAnticipacion))}',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF4C6B55)),
                            ),
                      onTap: () async {
                        // Los días antes de la anticipación mínima salen bloqueados
                        final picked = await elegirFechaEntrega(
                          context,
                          actual: _fechaEntrega,
                          diasMinimos: _diasAnticipacion,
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
                          backgroundColor: const Color(0xFF314C3B),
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
      prefixIcon: Icon(icon, color: const Color(0xFF314C3B)),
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
        borderSide: const BorderSide(color: Color(0xFF314C3B), width: 2),
      ),
    );
  }
}