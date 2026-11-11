import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/cliente.dart';

/// Acceso a la tabla clientes.
class ClienteService {
  ClienteService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  /// Clientes del taller en orden alfabético.
  Future<List<Cliente>> obtenerClientes(String tallerId) async {
    final data = await _supabase
        .from('clientes')
        .select('id, taller_id, perfil_id, nombre_completo, email, telefono')
        .eq('taller_id', tallerId)
        .order('nombre_completo', ascending: true);
    return data.map(Cliente.fromJson).toList();
  }

  /// Vista del cliente: su registro (clientes.id) en un taller, creado con
  /// los datos de su perfil si aún no existe (RPC mi_registro_en_taller).
  Future<String> miRegistroEnTaller(String tallerId) async {
    return await _supabase.rpc<String>('mi_registro_en_taller', params: {'p_taller_id': tallerId});
  }

  /// Registra un cliente en el taller. Si su correo coincide con una
  /// cuenta confirmada, la base de datos lo enlaza (perfil_id).
  Future<Cliente> crear({
    required String tallerId,
    required String nombreCompleto,
    String? email,
    String? telefono,
  }) async {
    final data = await _supabase
        .from('clientes')
        .insert({
          'taller_id': tallerId,
          'nombre_completo': nombreCompleto.trim(),
          'email': _textoONulo(email),
          'telefono': _textoONulo(telefono),
        })
        .select(_columnas)
        .single();
    return Cliente.fromJson(data);
  }

  Future<Cliente> actualizar(
    String clienteId, {
    required String nombreCompleto,
    String? email,
    String? telefono,
  }) async {
    final data = await _supabase
        .from('clientes')
        .update({
          'nombre_completo': nombreCompleto.trim(),
          'email': _textoONulo(email),
          'telefono': _textoONulo(telefono),
        })
        .eq('id', clienteId)
        .select(_columnas)
        .single();
    return Cliente.fromJson(data);
  }

  /// Solo admin y recepción (RLS); los pedidos del cliente impiden borrarlo.
  Future<void> eliminar(String clienteId) async {
    final borrados = await _supabase
        .from('clientes')
        .delete()
        .eq('id', clienteId)
        .select('id');
    if (borrados.isEmpty) {
      throw const PostgrestException(
        message: 'No tienes permiso para eliminar clientes.',
        code: '42501',
      );
    }
  }

  static const String _columnas =
      'id, taller_id, perfil_id, nombre_completo, email, telefono';

  static String? _textoONulo(String? valor) {
    final limpio = valor?.trim() ?? '';
    return limpio.isEmpty ? null : limpio;
  }

  /// Vista del cliente: sus registros en cada taller que lo atiende
  /// (filas de clientes enlazadas a su cuenta), con el nombre del taller.
  Future<List<Cliente>> obtenerMisRegistros() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    final data = await _supabase
        .from('clientes')
        .select('id, taller_id, perfil_id, nombre_completo, email, telefono, '
            'talleres (name)')
        .eq('perfil_id', userId);
    return data.map(Cliente.fromJson).toList();
  }
}
