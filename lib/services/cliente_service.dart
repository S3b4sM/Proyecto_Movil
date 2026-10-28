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
