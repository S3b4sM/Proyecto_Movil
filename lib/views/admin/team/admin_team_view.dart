import '../../../services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/app_colors.dart';

class AdminTeamView extends StatefulWidget {
  final String tallerId;
  const AdminTeamView({super.key, required this.tallerId});

  @override
  State<AdminTeamView> createState() => _AdminTeamViewState();
}

class _AdminTeamViewState extends State<AdminTeamView> {
  final _supabase = Supabase.instance.client;

  List<Map<String, dynamic>> _members = [];
  bool _isLoading = true;
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMembers() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final data = await _supabase
          .from('taller_members')
          .select('id, user_id, role, created_at, profiles(full_name, phone)')
          .eq('taller_id', widget.tallerId)
          .order('created_at', ascending: true);

      if (mounted) {
        setState(() {
          _members = List<Map<String, dynamic>>.from(data as List);
        });
      }
    } catch (_) {
      try {
        final data = await _supabase
            .from('taller_members')
            .select('id, user_id, role, created_at')
            .eq('taller_id', widget.tallerId)
            .order('created_at', ascending: true);
        if (mounted) {
          setState(() {
            _members = List<Map<String, dynamic>>.from(data as List);
          });
        }
      } catch (_) {
        if (mounted) setState(() => _members = []);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> get _membersFiltrados {
    if (_searchQuery.trim().isEmpty) return _members;
    final query = _searchQuery.toLowerCase();
    return _members.where((m) {
      final profile = m['profiles'] as Map<String, dynamic>?;
      final name = (profile?['full_name'] as String? ?? '').toLowerCase();
      final role = (m['role'] as String? ?? '').toLowerCase();
      final phone = (profile?['phone'] as String? ?? '').toLowerCase();
      return name.contains(query) || role.contains(query) || phone.contains(query);
    }).toList();
  }

  // ELIMINAR MIEMBRO
  Future<void> _eliminarMiembro(String memberId, String nombre) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Eliminar Miembro',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        content: Text(
          '¿Estás seguro de que deseas remover a "$nombre" de tu taller? Perderá el acceso al sistema.',
          style: const TextStyle(color: AppColors.textGrey, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar', style: TextStyle(color: AppColors.textGrey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await _supabase.from('taller_members').delete().eq('id', memberId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Miembro eliminado del equipo.'),
            backgroundColor: AppColors.primaryGreen,
          ),
        );
      }
      _loadMembers();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al eliminar: $e'), backgroundColor: AppColors.danger),
        );
      }
    }
  }

  // EDITAR ROL DE MIEMBRO
  void _mostrarOpcionesEdicion(String memberId, String currentRole, String nombre) {
    String selectedRole = currentRole;
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx2, setModalState) => Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Editar rol de $nombre',
                style: const TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Sastre')),
                      selected: selectedRole == 'tailor',
                      selectedColor: AppColors.lightGreen,
                      labelStyle: TextStyle(
                        color: selectedRole == 'tailor' ? AppColors.primaryGreen : AppColors.textGrey,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (val) {
                        if (val) setModalState(() => selectedRole = 'tailor');
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Recepcionista')),
                      selected: selectedRole == 'receptionist',
                      selectedColor: AppColors.lightGreen,
                      labelStyle: TextStyle(
                        color: selectedRole == 'receptionist' ? AppColors.primaryGreen : AppColors.textGrey,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (val) {
                        if (val) setModalState(() => selectedRole = 'receptionist');
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGreen,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          setModalState(() => isSubmitting = true);
                          try {
                            await _supabase.from('taller_members').update({'role': selectedRole}).eq('id', memberId);
                            if (mounted) {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Rol actualizado con éxito.'),
                                  backgroundColor: AppColors.primaryGreen,
                                ),
                              );
                              _loadMembers();
                            }
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.danger),
                              );
                            }
                          } finally {
                            setModalState(() => isSubmitting = false);
                          }
                        },
                  child: isSubmitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Text(
                          'Guardar Cambios',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddMemberModal() {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    String selectedRole = 'tailor';
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx2, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Registrar Miembro',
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
                  const SizedBox(height: 4),
                  const Text(
                    'Se enviará un correo de confirmación al nuevo usuario.',
                    style: TextStyle(fontSize: 13, color: AppColors.textGrey),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: nameCtrl,
                    decoration: _inputDecoration('Nombre completo', Icons.person_outline),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Ingresa el nombre' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: _inputDecoration('Correo electrónico', Icons.email_outlined),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Ingresa el correo';
                      if (!v.contains('@')) return 'Correo no válido';
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: passwordCtrl,
                    obscureText: true,
                    decoration: _inputDecoration('Contraseña inicial (mín. 8 caracteres)', Icons.lock_outline),
                    validator: (v) {
                      if (v == null || v.trim().length < 8) return 'Mínimo 8 caracteres';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Rol asignado',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(child: Text('Sastre')),
                          selected: selectedRole == 'tailor',
                          selectedColor: AppColors.lightGreen,
                          labelStyle: TextStyle(
                            color: selectedRole == 'tailor' ? AppColors.primaryGreen : AppColors.textGrey,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (val) {
                            if (val) setModalState(() => selectedRole = 'tailor');
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(child: Text('Recepcionista')),
                          selected: selectedRole == 'receptionist',
                          selectedColor: AppColors.lightGreen,
                          labelStyle: TextStyle(
                            color: selectedRole == 'receptionist' ? AppColors.primaryGreen : AppColors.textGrey,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (val) {
                            if (val) setModalState(() => selectedRole = 'receptionist');
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryGreen,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              if (!formKey.currentState!.validate()) return;
                              setModalState(() => isSubmitting = true);

                              try {
                                final authRes = await _supabase.auth.signUp(
                                  email: emailCtrl.text.trim(),
                                  password: passwordCtrl.text.trim(),
                                  data: {
                                    'full_name': nameCtrl.text.trim(),
                                    'role': selectedRole,
                                    'taller_id': widget.tallerId,
                                  },
                                );

                                AuthService.validarNuevoRegistro(authRes);
                                final newUserId = authRes.user?.id;
                                if (newUserId != null && widget.tallerId.isNotEmpty) {
                                  await _supabase.from('taller_members').upsert({
                                    'taller_id': widget.tallerId,
                                    'user_id': newUserId,
                                    'role': selectedRole,
                                  });
                                }

                                if (mounted) {
                                  Navigator.pop(ctx);
                                  await _loadMembers();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Row(
                                        children: [
                                          Icon(Icons.mark_email_read_outlined, color: Colors.white),
                                          SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              'Se ha enviado un correo de confirmación al nuevo usuario.',
                                              style: TextStyle(fontWeight: FontWeight.w500),
                                            ),
                                          ),
                                        ],
                                      ),
                                      backgroundColor: AppColors.primaryGreen,
                                      duration: Duration(seconds: 4),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              } catch (e) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Error: $e'),
                                      backgroundColor: AppColors.danger,
                                    ),
                                  );
                                }
                              } finally {
                                setModalState(() => isSubmitting = false);
                              }
                            },
                      child: isSubmitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : const Text(
                              'Crear y Enviar Invitación',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) => InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: AppColors.textGrey, fontSize: 13.5),
        prefixIcon: Icon(icon, color: AppColors.textGrey, size: 20),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cabecera
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Equipo y Roles',
                        style: TextStyle(
                          fontFamily: 'Georgia',
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Gestión del personal del taller',
                        style: TextStyle(fontSize: 13, color: AppColors.textGrey),
                      ),
                    ],
                  ),
                  GestureDetector(
                    onTap: _loadMembers,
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
            ),
            const SizedBox(height: 16),

            // Buscador idéntico al del cliente (Buscador mapa/chat)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                height: 48,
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
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (val) => setState(() => _searchQuery = val),
                  decoration: const InputDecoration(
                    hintText: 'Buscar por nombre, rol o teléfono...',
                    hintStyle: TextStyle(fontSize: 13.5, color: AppColors.textGrey),
                    prefixIcon: Icon(Icons.search, color: AppColors.textGrey, size: 20),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Lista de Miembros
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: AppColors.primaryGreen),
                    )
                  : _membersFiltrados.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.group_outlined,
                                size: 56,
                                color: AppColors.borderColor,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _searchQuery.isNotEmpty
                                    ? 'No se encontraron miembros para "$_searchQuery"'
                                    : 'No hay miembros registrados aún',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  color: AppColors.textGrey,
                                ),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          color: AppColors.primaryGreen,
                          onRefresh: _loadMembers,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                            itemCount: _membersFiltrados.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final member = _membersFiltrados[index];
                              return _MemberCard(
                                member: member,
                                onEdit: (id, rol, nombre) =>
                                    _mostrarOpcionesEdicion(id, rol, nombre),
                                onDelete: (id, nombre) =>
                                    _eliminarMiembro(id, nombre),
                              );
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddMemberModal,
        backgroundColor: AppColors.primaryGreen,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        icon: const Icon(Icons.person_add_alt_1, color: Colors.white),
        label: const Text(
          'Nuevo Miembro',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5),
        ),
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  final Map<String, dynamic> member;
  final Function(String, String, String) onEdit;
  final Function(String, String) onDelete;

  const _MemberCard({
    required this.member,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final memberId = member['id'] as String;
    final role = (member['role'] as String? ?? 'tailor').toLowerCase();
    final profile = member['profiles'] as Map<String, dynamic>?;

    final fullName = profile?['full_name'] as String? ?? 'Miembro del personal';
    final phone = profile?['phone'] as String? ?? '';
    final isOwner = role == 'admin';
    final isTailor = role == 'tailor' || role == 'sastre';

    String roleLabel = 'Sastre';
    Color roleColor = AppColors.accentGreen;
    Color roleBg = AppColors.lightGreen;

    if (isOwner) {
      roleLabel = 'Administrador / Dueño';
      roleColor = AppColors.primaryGreen;
      roleBg = AppColors.lightGreen;
    } else if (!isTailor) {
      roleLabel = 'Recepcionista';
      roleColor = const Color(0xFF7C3AED);
      roleBg = const Color(0xFFF3E8FF);
    }

    final initial = fullName.isNotEmpty ? fullName[0].toUpperCase() : 'M';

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
          // Avatar circular con el estilo del cliente (fondo suave e inicial en negrita)
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: roleBg,
              shape: BoxShape.circle,
              border: Border.all(
                color: roleColor.withValues(alpha: 0.25),
                width: 1.5,
              ),
            ),
            child: Center(
              child: Text(
                initial,
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: roleColor,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fullName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                if (phone.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    phone,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textGrey,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: roleBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    roleLabel,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: roleColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!isOwner) ...[
            const SizedBox(width: 8),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, color: AppColors.textGrey),
              color: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              onSelected: (val) {
                if (val == 'editar') onEdit(memberId, role, fullName);
                if (val == 'eliminar') onDelete(memberId, fullName);
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(
                  value: 'editar',
                  child: Row(
                    children: [
                      Icon(Icons.edit_outlined, size: 18, color: AppColors.textDark),
                      SizedBox(width: 10),
                      Text('Cambiar Rol', style: TextStyle(fontSize: 13.5)),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'eliminar',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline, color: AppColors.danger, size: 18),
                      SizedBox(width: 10),
                      Text('Eliminar', style: TextStyle(color: AppColors.danger, fontSize: 13.5)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
