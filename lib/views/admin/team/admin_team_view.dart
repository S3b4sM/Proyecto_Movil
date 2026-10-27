import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminTeamView extends StatefulWidget {
  final String tallerId;

  const AdminTeamView({super.key, required this.tallerId});

  @override
  State<AdminTeamView> createState() => _AdminTeamViewState();
}

class _AdminTeamViewState extends State<AdminTeamView> {
  final _supabase = Supabase.instance.client;

  static const Color _primary = Color(0xFF1A4331);
  static const Color _bg = Color(0xFFF8FAFC);
  static const Color _textDark = Color(0xFF0F172A);
  static const Color _textGrey = Color(0xFF64748B);

  List<Map<String, dynamic>> _members = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      // Intentar traer los miembros con el perfil asociado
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
      // Fallback en caso de que profiles no esté relacionado por FK directa o falle join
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

  void _showAddMemberModal() {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    String selectedRole = 'tailor'; // 'tailor' (Sastre) o 'receptionist' (Recepcionista)
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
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
                        'Registrar Miembro del Equipo',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: _textDark,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(Icons.close, color: _textGrey),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Registra sastres o recepcionistas para colaborar en tu taller.',
                    style: TextStyle(fontSize: 13, color: _textGrey),
                  ),
                  const SizedBox(height: 20),

                  // Nombre completo
                  TextFormField(
                    controller: nameCtrl,
                    decoration: _inputDecoration('Nombre completo', Icons.person_outline),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Ingresa el nombre' : null,
                  ),
                  const SizedBox(height: 14),

                  // Correo electrónico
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

                  // Contraseña temporal
                  TextFormField(
                    controller: passwordCtrl,
                    obscureText: true,
                    decoration: _inputDecoration('Contraseña inicial (mín. 8 caracteres)', Icons.lock_outline),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Ingresa una contraseña';
                      if (v.trim().length < 8) return 'Mínimo 8 caracteres';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // Selector de Rol
                  const Text(
                    'Rol asignado',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _textDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(child: Text('Sastre')),
                          selected: selectedRole == 'tailor',
                          selectedColor: _primary.withValues(alpha: 0.15),
                          labelStyle: TextStyle(
                            color: selectedRole == 'tailor' ? _primary : _textGrey,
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
                          selectedColor: _primary.withValues(alpha: 0.15),
                          labelStyle: TextStyle(
                            color: selectedRole == 'receptionist' ? _primary : _textGrey,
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

                  // Botón de registro
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              if (!formKey.currentState!.validate()) return;
                              setModalState(() => isSubmitting = true);

                              final messenger = ScaffoldMessenger.of(context);
                              final nav = Navigator.of(context);

                              try {
                                // Registro con Supabase Auth pasando metadata
                                final authRes = await _supabase.auth.signUp(
                                  email: emailCtrl.text.trim(),
                                  password: passwordCtrl.text.trim(),
                                  data: {
                                    'full_name': nameCtrl.text.trim(),
                                    'role': selectedRole,
                                    'taller_id': widget.tallerId,
                                  },
                                );

                                final newUserId = authRes.user?.id;
                                if (newUserId != null && widget.tallerId.isNotEmpty) {
                                  // Asignar en taller_members explícitamente si aún no existe
                                  await _supabase.from('taller_members').upsert({
                                    'taller_id': widget.tallerId,
                                    'user_id': newUserId,
                                    'role': selectedRole,
                                  });
                                }

                                nav.pop();
                                await _loadMembers();

                                // Mostrar alerta requerida por instrucciones:
                                messenger.showSnackBar(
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
                                    backgroundColor: _primary,
                                    duration: Duration(seconds: 4),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              } catch (e) {
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text('Error al registrar usuario: $e'),
                                    backgroundColor: Colors.red.shade700,
                                  ),
                                );
                              } finally {
                                setModalState(() => isSubmitting = false);
                              }
                            },
                      child: isSubmitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'Crear y Enviar Invitación',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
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
        prefixIcon: Icon(icon, color: _textGrey, size: 20),
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _primary, width: 1.5),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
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
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: _textDark,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Gestión del personal del taller',
                        style: TextStyle(fontSize: 13, color: _textGrey),
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: _loadMembers,
                    icon: const Icon(Icons.refresh, color: _primary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Lista de Miembros
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: _primary))
                  : _members.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.group_outlined,
                                  size: 64, color: Colors.grey.shade300),
                              const SizedBox(height: 12),
                              const Text(
                                'No hay miembros registrados aún',
                                style: TextStyle(fontSize: 15, color: _textGrey),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          color: _primary,
                          onRefresh: _loadMembers,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                            itemCount: _members.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final member = _members[index];
                              return _MemberCard(member: member);
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddMemberModal,
        backgroundColor: _primary,
        icon: const Icon(Icons.person_add_alt_1, color: Colors.white),
        label: const Text(
          'Nuevo Miembro',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  final Map<String, dynamic> member;

  const _MemberCard({required this.member});

  @override
  Widget build(BuildContext context) {
    final role = (member['role'] as String? ?? 'tailor').toLowerCase();
    final profile = member['profiles'] as Map<String, dynamic>?;
    final fullName = profile?['full_name'] as String? ?? 'Miembro del personal';
    final phone = profile?['phone'] as String? ?? '';

    final isOwner = role == 'admin';
    final isTailor = role == 'tailor' || role == 'sastre';

    String roleLabel = 'Sastre';
    Color roleColor = const Color(0xFF0369A1);
    Color roleBg = const Color(0xFFE0F2FE);
    IconData roleIcon = Icons.cut_outlined;

    if (isOwner) {
      roleLabel = 'Administrador / Dueño';
      roleColor = const Color(0xFF1A4331);
      roleBg = const Color(0xFFDCFCE7);
      roleIcon = Icons.admin_panel_settings_outlined;
    } else if (!isTailor) {
      roleLabel = 'Recepcionista';
      roleColor = const Color(0xFF7C3AED);
      roleBg = const Color(0xFFF3E8FF);
      roleIcon = Icons.support_agent_outlined;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: roleBg,
              shape: BoxShape.circle,
            ),
            child: Icon(roleIcon, color: roleColor, size: 22),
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
                    color: Color(0xFF0F172A),
                  ),
                ),
                if (phone.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    phone,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ],
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: roleBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    roleLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: roleColor,
                    ),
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
