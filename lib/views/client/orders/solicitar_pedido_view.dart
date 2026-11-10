import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../shared/widgets/resenas_widgets.dart';

class SolicitarPedidoView extends StatefulWidget {
  final String tallerId;
  final String tallerNombre;

  const SolicitarPedidoView({
    super.key,
    required this.tallerId,
    required this.tallerNombre,
  });

  @override
  State<SolicitarPedidoView> createState() => _SolicitarPedidoViewState();
}

class _SolicitarPedidoViewState extends State<SolicitarPedidoView> {
  final _formKey = GlobalKey<FormState>();
  final _supabase = Supabase.instance.client;
  
  final _descripcionController = TextEditingController();
  bool _isSaving = false;

  final Color _primaryGreen = const Color(0xFF1A4331);

  @override
  void dispose() {
    _descripcionController.dispose();
    super.dispose();
  }

  Future<void> _enviarSolicitud() async {
    if (!_formKey.currentState!.validate()) return;
    
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    setState(() => _isSaving = true);

    try {
      final perfil = await _supabase
          .from('profiles')
          .select('full_name, phone')
          .eq('id', user.id)
          .maybeSingle();

      if (perfil == null) throw Exception("Perfil no encontrado.");

      final clienteExistente = await _supabase
          .from('clientes')
          .select('id')
          .eq('taller_id', widget.tallerId)
          .eq('perfil_id', user.id)
          .maybeSingle();

      String clienteId;

      if (clienteExistente == null) {
        final nuevoCliente = await _supabase.from('clientes').insert({
          'taller_id': widget.tallerId,
          'perfil_id': user.id,
          'nombre_completo': perfil['full_name'] ?? 'Cliente Nuevo',
          'email': user.email,
          'telefono': perfil['phone'],
        }).select('id').single();
        
        clienteId = nuevoCliente['id'];
      } else {
        clienteId = clienteExistente['id'];
      }

      await _supabase.from('pedidos').insert({
        'taller_id': widget.tallerId,
        'cliente_id': clienteId,
        'prenda_id': null, 
        'precio_total': 0, 
        'observaciones': _descripcionController.text.trim(), 
        'estado': 'Pendiente', 
      });

      if (mounted) {
        Navigator.pop(context); // Regresa al mapa
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('¡Solicitud enviada al taller con éxito!'),
            backgroundColor: _primaryGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Solicitar Pedido', style: TextStyle(color: Colors.black87, fontSize: 16)),
            Text(widget.tallerNombre, style: TextStyle(color: _primaryGreen, fontSize: 13, fontWeight: FontWeight.bold)),
          ],
        ),
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '¿Qué necesitas confeccionar o arreglar?',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 8),
              const Text(
                'Describe tu idea, el tipo de tela o los ajustes que necesitas. El sastre revisará tu solicitud y te dará un precio.',
                style: TextStyle(fontSize: 14, color: Color(0xFF64748B), height: 1.4),
              ),
              const SizedBox(height: 24),
              
              TextFormField(
                controller: _descripcionController,
                maxLines: 6,
                decoration: _inputDecoration('Ej: Quiero hacer un vestido rojo de gala para un evento...', Icons.edit_note),
                validator: (val) => val == null || val.trim().length < 10 
                    ? 'Por favor explica un poco más los detalles de tu solicitud.' 
                    : null,
              ),
              const SizedBox(height: 32),

              ElevatedButton(
                onPressed: _isSaving ? null : _enviarSolicitud,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryGreen,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _isSaving
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('Enviar Solicitud al Sastre', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 32),
              // Lo que opinan otros clientes antes de pedir
              SeccionResenasTaller(tallerId: widget.tallerId),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Padding(
        padding: const EdgeInsets.only(bottom: 80.0), // Eleva el icono para campos multilínea
        child: Icon(icon, color: _primaryGreen),
      ),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: _primaryGreen, width: 2)),
    );
  }
}