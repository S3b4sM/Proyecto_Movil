import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/busqueda.dart';
import '../../models/resena.dart';
import '../../services/resenas_service.dart';
import '../../shared/widgets/filtros_lista.dart';
import '../../shared/widgets/resenas_widgets.dart';

class TailorClientsView extends StatefulWidget {
  final String tallerId;

  const TailorClientsView({
    super.key,
    required this.tallerId,
  });

  @override
  State<TailorClientsView> createState() => _TailorClientsViewState();
}

class _TailorClientsViewState extends State<TailorClientsView> {
  final SupabaseClient _supabase = Supabase.instance.client;
  bool _isLoading = true;
  List<Map<String, dynamic>> _clientes = [];
  List<Map<String, dynamic>> _clientesFiltrados = [];
  final TextEditingController _searchController = TextEditingController();
  Map<String, ResumenCalificacion> _reputacion = {};

  @override
  void initState() {
    super.initState();
    _fetchClientes();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchClientes() async {
    setState(() => _isLoading = true);
    try {
      // Consultar los clientes de este taller
      final response = await _supabase
          .from('clientes')
          .select('id, nombre_completo, email, telefono, perfil_id, created_at')
          .eq('taller_id', widget.tallerId)
          .order('nombre_completo', ascending: true);
      final data = List<Map<String, dynamic>>.from(response);

      if (!mounted) return;
      setState(() {
        _clientes = data;
        _isLoading = false;
      });
      // Conserva lo que se estaba buscando al recargar la lista
      _filtrarClientes(_searchController.text);
      _cargarReputacion();
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  /// Promedio que los talleres le han dado a cada cliente (sin la
  /// migración de reseñas, la lista se ve igual que antes).
  Future<void> _cargarReputacion() async {
    try {
      final reputacion = await ResenasService().resumenClientes([
        for (final c in _clientes) c['id'] as String,
      ]);
      if (mounted) setState(() => _reputacion = reputacion);
    } catch (e) {
      debugPrint('No se pudo cargar la reputación de los clientes: $e');
    }
  }

  /// Por nombre, correo o teléfono, sin importar tildes ni mayúsculas.
  void _filtrarClientes(String query) {
    setState(() {
      _clientesFiltrados = _clientes
          .where((c) => coincideBusqueda(query, [
                c['nombre_completo'] as String?,
                c['email'] as String?,
                c['telefono'] as String?,
              ]))
          .toList();
    });
  }

  // ELIMINAR CLIENTE
  Future<void> _eliminarCliente(String clienteId, String nombre) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar Cliente'),
        content: Text('¿Estás seguro de que deseas eliminar a "$nombre"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await _supabase.from('clientes').delete().eq('id', clienteId);
      _fetchClientes();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cliente eliminado correctamente'),
            backgroundColor: Color(0xFF1A4331),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al eliminar cliente: $e')),
        );
      }
    }
  }

  // Campos opcionales vacíos se guardan como null (el correo es único por taller)
  String? _textoONulo(String valor) {
    final limpio = valor.trim();
    return limpio.isEmpty ? null : limpio;
  }

  // MODAL PARA CREAR / EDITAR CLIENTE
  void _mostrarFormularioCliente({Map<String, dynamic>? cliente}) {
    final isEditing = cliente != null;
    final nombreCtrl = TextEditingController(text: cliente?['nombre_completo'] ?? '');
    final emailCtrl = TextEditingController(text: cliente?['email'] ?? '');
    final telefonoCtrl = TextEditingController(text: cliente?['telefono'] ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.only(
          top: 24,
          left: 20,
          right: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isEditing ? 'Editar Cliente' : 'Nuevo Cliente',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1A4331),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nombreCtrl,
                decoration: _inputDecoration('Nombre completo', Icons.person_outline),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: _inputDecoration('Correo electrónico', Icons.email_outlined),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: telefonoCtrl,
                keyboardType: TextInputType.phone,
                decoration: _inputDecoration('Teléfono / WhatsApp', Icons.phone_outlined),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1A4331),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () async {
                    if (nombreCtrl.text.trim().isEmpty) return;

                    try {
                      if (isEditing) {
                        await _supabase.from('clientes').update({
                          'nombre_completo': nombreCtrl.text.trim(),
                          'email': _textoONulo(emailCtrl.text),
                          'telefono': _textoONulo(telefonoCtrl.text),
                        }).eq('id', cliente['id']);
                      } else {
                        await _supabase.from('clientes').insert({
                          'taller_id': widget.tallerId,
                          'nombre_completo': nombreCtrl.text.trim(),
                          'email': _textoONulo(emailCtrl.text),
                          'telefono': _textoONulo(telefonoCtrl.text),
                        });
                      }

                      if (mounted) {
                        Navigator.pop(ctx);
                        _fetchClientes();
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error al guardar cliente: $e')),
                        );
                      }
                    }
                  },
                  child: Text(
                    isEditing ? 'Actualizar Cliente' : 'Guardar Cliente',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // MODAL PARA REGISTRAR / CONSULTAR MEDIDAS (JSONB)
  void _mostrarGestionMedidas(String clienteId, String nombreCliente) async {
    // Cargar medidas existentes del cliente
    Map<String, dynamic> datosMedidas = {};
    try {
      final res = await _supabase
          .from('medidas_clientes')
          .select('datos_medidas')
          .eq('cliente_id', clienteId)
          .eq('taller_id', widget.tallerId)
          .maybeSingle();

      if (res != null && res['datos_medidas'] != null) {
        datosMedidas = Map<String, dynamic>.from(res['datos_medidas']);
      }
    } catch (_) {}

    final pechoCtrl = TextEditingController(text: datosMedidas['pecho']?.toString() ?? '');
    final cinturaCtrl = TextEditingController(text: datosMedidas['cintura']?.toString() ?? '');
    final caderaCtrl = TextEditingController(text: datosMedidas['cadera']?.toString() ?? '');
    final largoMangaCtrl = TextEditingController(text: datosMedidas['largo_manga']?.toString() ?? '');
    final largoPantalonCtrl = TextEditingController(text: datosMedidas['largo_pantalon']?.toString() ?? '');
    final cuelloCtrl = TextEditingController(text: datosMedidas['cuello']?.toString() ?? '');

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.only(
          top: 24,
          left: 20,
          right: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ficha Anatómica: $nombreCliente',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1A4331),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Medidas en centímetros (cm)',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _buildMedidaField(pechoCtrl, 'Pecho / Busto')),
                  const SizedBox(width: 12),
                  Expanded(child: _buildMedidaField(cinturaCtrl, 'Cintura')),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _buildMedidaField(caderaCtrl, 'Cadera')),
                  const SizedBox(width: 12),
                  Expanded(child: _buildMedidaField(cuelloCtrl, 'Cuello')),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _buildMedidaField(largoMangaCtrl, 'Largo Manga')),
                  const SizedBox(width: 12),
                  Expanded(child: _buildMedidaField(largoPantalonCtrl, 'Largo Pantalón')),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1A4331),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () async {
                    final jsonMedidas = {
                      'pecho': pechoCtrl.text.trim(),
                      'cintura': cinturaCtrl.text.trim(),
                      'cadera': caderaCtrl.text.trim(),
                      'cuello': cuelloCtrl.text.trim(),
                      'largo_manga': largoMangaCtrl.text.trim(),
                      'largo_pantalon': largoPantalonCtrl.text.trim(),
                    };

                    try {
                      await _supabase.from('medidas_clientes').upsert({
                        'cliente_id': clienteId,
                        'taller_id': widget.tallerId,
                        'datos_medidas': jsonMedidas,
                        'updated_at': DateTime.now().toIso8601String(),
                      }, onConflict: 'cliente_id,taller_id');

                      if (mounted) {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Medidas actualizadas correctamente'),
                            backgroundColor: Color(0xFF1A4331),
                          ),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error al guardar medidas: $e')),
                        );
                      }
                    }
                  },
                  child: const Text(
                    'Guardar Medidas',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMedidaField(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        suffixText: 'cm',
        filled: true,
        fillColor: Colors.grey.shade50,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Clientes del Taller',
          style: TextStyle(color: Color(0xFF1A4331), fontWeight: FontWeight.bold),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _mostrarFormularioCliente(),
        backgroundColor: const Color(0xFF1A4331),
        icon: const Icon(Icons.person_add, color: Colors.white),
        label: const Text('Nuevo Cliente', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: Column(
        children: [
          // Buscador de Clientes
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: CampoBusqueda(
              controller: _searchController,
              onChanged: _filtrarClientes,
              hint: 'Buscar cliente por nombre, correo o teléfono',
            ),
          ),

          // Lista de Clientes
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: Color(0xFF1A4331)))
                : _clientesFiltrados.isEmpty
                    ? Center(
                        child: Text(
                          _searchController.text.trim().isEmpty
                              ? 'No se encontraron clientes registrados'
                              : 'Ningún cliente coincide con "${_searchController.text.trim()}"',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _clientesFiltrados.length,
                        itemBuilder: (context, index) {
                          final cliente = _clientesFiltrados[index];
                          final nombre = cliente['nombre_completo'] ?? 'Cliente sin nombre';
                          final email = cliente['email'] ?? 'Sin correo';

                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.03),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              leading: CircleAvatar(
                                backgroundColor: const Color(0xFF1A4331).withValues(alpha: 0.1),
                                child: Text(
                                  nombre.isNotEmpty ? nombre[0].toUpperCase() : 'C',
                                  style: const TextStyle(
                                    color: Color(0xFF1A4331),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              title: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      nombre,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1A4331)),
                                    ),
                                  ),
                                  // Reputación del cliente en todos los talleres
                                  if (_reputacion[cliente['id']] case final r?) ...[
                                    const SizedBox(width: 6),
                                    Tooltip(
                                      message: 'Calificación que le han dado los talleres',
                                      child: InsigniaCalificacion(resumen: r, tamano: 11),
                                    ),
                                  ],
                                ],
                              ),
                              subtitle: Text(email, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // Botón Ficha de Medidas
                                  IconButton(
                                    icon: const Icon(Icons.straighten, color: Color(0xFF1A4331)),
                                    tooltip: 'Medidas',
                                    onPressed: () => _mostrarGestionMedidas(cliente['id'], nombre),
                                  ),
                                  // Menú Opciones (Editar / Eliminar)
                                  PopupMenuButton<String>(
                                    onSelected: (val) {
                                      if (val == 'editar') {
                                        _mostrarFormularioCliente(cliente: cliente);
                                      } else if (val == 'eliminar') {
                                        _eliminarCliente(cliente['id'], nombre);
                                      }
                                    },
                                    itemBuilder: (context) => [
                                      const PopupMenuItem<String>(
                                        value: 'editar',
                                        child: Row(
                                          children: [
                                            Icon(Icons.edit, size: 18),
                                            SizedBox(width: 8),
                                            Text('Editar'),
                                          ],
                                        ),
                                      ),
                                      const PopupMenuItem<String>(
                                        value: 'eliminar',
                                        child: Row(
                                          children: [
                                            Icon(Icons.delete, color: Colors.red, size: 18),
                                            SizedBox(width: 8),
                                            Text('Eliminar', style: TextStyle(color: Colors.red)),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}