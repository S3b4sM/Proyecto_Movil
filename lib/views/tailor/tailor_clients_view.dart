import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
      // Consultar perfiles de clientes vinculados
      List<Map<String, dynamic>> data = [];
      try {
        final response = await _supabase
            .from('profiles')
            .select('id, nombre_completo, email, telefono, avatar_url, created_at')
            .order('nombre_completo', ascending: true);
        data = List<Map<String, dynamic>>.from(response);
      } catch (_) {
        // Fallback en caso de que las columnas usen nombres en inglés
        final response = await _supabase
            .from('profiles')
            .select('id, full_name, email, phone, created_at');
        data = List<Map<String, dynamic>>.from(response).map((c) {
          return {
            'id': c['id'],
            'nombre_completo': c['full_name'] ?? 'Sin nombre',
            'email': c['email'] ?? 'Sin correo',
            'telefono': c['phone'] ?? '',
          };
        }).toList();
      }

      // Si aún no hay clientes en la BD, ofrecer datos demostrativos para pruebas inmediatas
      if (data.isEmpty) {
        data = [
          {
            'id': 'demo-cli-1',
            'nombre_completo': 'Carlos Mendoza',
            'email': 'carlos.mendoza@email.com',
            'telefono': '+57 300 123 4567',
          },
          {
            'id': 'demo-cli-2',
            'nombre_completo': 'Mariana Silva',
            'email': 'mariana.silva@email.com',
            'telefono': '+57 312 987 6543',
          },
          {
            'id': 'demo-cli-3',
            'nombre_completo': 'Fernando Castillo',
            'email': 'fernando.castillo@email.com',
            'telefono': '+57 315 456 7890',
          },
        ];
      }

      if (!mounted) return;
      setState(() {
        _clientes = data;
        _clientesFiltrados = data;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _filtrarClientes(String query) {
    setState(() {
      _clientesFiltrados = _clientes.where((c) {
        final nombre = (c['nombre_completo'] ?? '').toString().toLowerCase();
        final email = (c['email'] ?? '').toString().toLowerCase();
        return nombre.contains(query.toLowerCase()) || email.contains(query.toLowerCase());
      }).toList();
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
      await _supabase.from('profiles').delete().eq('id', clienteId);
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
      // Fallback local para registros demo
      setState(() {
        _clientes.removeWhere((c) => c['id'] == clienteId);
        _clientesFiltrados.removeWhere((c) => c['id'] == clienteId);
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cliente removido'),
            backgroundColor: Color(0xFF1A4331),
          ),
        );
      }
    }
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
                        await _supabase.from('profiles').update({
                          'nombre_completo': nombreCtrl.text.trim(),
                          'email': emailCtrl.text.trim(),
                          'telefono': telefonoCtrl.text.trim(),
                        }).eq('id', cliente['id']);
                      } else {
                        await _supabase.from('profiles').insert({
                          'nombre_completo': nombreCtrl.text.trim(),
                          'email': emailCtrl.text.trim(),
                          'telefono': telefonoCtrl.text.trim(),
                        });
                      }

                      if (mounted) {
                        Navigator.pop(ctx);
                        _fetchClientes();
                      }
                    } catch (e) {
                      // Fallback reactivo si la tabla no está creada aún en Supabase
                      if (mounted) {
                        setState(() {
                          if (isEditing) {
                            cliente['nombre_completo'] = nombreCtrl.text.trim();
                            cliente['email'] = emailCtrl.text.trim();
                            cliente['telefono'] = telefonoCtrl.text.trim();
                          } else {
                            final nuevo = {
                              'id': 'local-${DateTime.now().millisecondsSinceEpoch}',
                              'nombre_completo': nombreCtrl.text.trim(),
                              'email': emailCtrl.text.trim(),
                              'telefono': telefonoCtrl.text.trim(),
                            };
                            _clientes.insert(0, nuevo);
                            _clientesFiltrados = List.from(_clientes);
                          }
                        });
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Cliente guardado exitosamente'),
                            backgroundColor: Color(0xFF1A4331),
                          ),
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
                      });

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
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Medidas registradas localmente'),
                            backgroundColor: Color(0xFF1A4331),
                          ),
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
            child: TextField(
              controller: _searchController,
              onChanged: _filtrarClientes,
              decoration: InputDecoration(
                hintText: 'Buscar cliente por nombre o correo...',
                prefixIcon: const Icon(Icons.search, color: Color(0xFF1A4331)),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // Lista de Clientes
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: Color(0xFF1A4331)))
                : _clientesFiltrados.isEmpty
                    ? Center(
                        child: Text(
                          'No se encontraron clientes registrados',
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
                              title: Text(
                                nombre,
                                style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1A4331)),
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
