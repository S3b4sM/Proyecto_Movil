import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/app_error.dart';
import '../../../services/cliente_service.dart';
import '../../../services/taller_service.dart';
import '../../../shared/widgets/formulario_widgets.dart';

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

  /// Para cuándo lo necesita el cliente (opcional). No puede ser antes de
  /// la anticipación mínima del taller.
  DateTime? _fechaDeseada;
  int _diasAnticipacion = 0;

  final Color _primaryGreen = const Color(0xFF314C3B);

  @override
  void initState() {
    super.initState();
    TallerService().diasAnticipacion(widget.tallerId).then((dias) {
      if (mounted) setState(() => _diasAnticipacion = dias);
    });
  }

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
      // Su registro en el taller (se crea con los datos de su perfil si es
      // la primera vez que le pide algo)
      final clienteId = await ClienteService().miRegistroEnTaller(widget.tallerId);

      await _supabase.from('pedidos').insert({
        'taller_id': widget.tallerId,
        'cliente_id': clienteId,
        'prenda_id': null, 
        'precio_total': 0, 
        'observaciones': _descripcionController.text.trim(),
        'estado': 'Pendiente',
        if (_fechaDeseada case final fecha?)
          'fecha_entrega': '${fecha.year}-${fecha.month.toString().padLeft(2, '0')}-${fecha.day.toString().padLeft(2, '0')}',
      });

      if (mounted) {
        Navigator.pop(context); // Regresa al perfil del taller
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
          SnackBar(content: Text(mensajeDeError(e)), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EA),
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
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E2A22)),
              ),
              const SizedBox(height: 8),
              const Text(
                'Describe tu idea, el tipo de tela o los ajustes que necesitas. El sastre revisará tu solicitud y te dará un precio.',
                style: TextStyle(fontSize: 14, color: Color(0xFF6E776C), height: 1.4),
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
              const SizedBox(height: 16),

              // Los días antes de la anticipación del taller salen bloqueados
              SelectorFecha(
                etiqueta: '¿Para cuándo lo necesitas? (opcional)',
                fecha: _fechaDeseada,
                diasMinimos: _diasAnticipacion,
                onCambio: (fecha) => setState(() => _fechaDeseada = fecha),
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