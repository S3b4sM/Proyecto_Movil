import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/cita.dart';

/// Citas del taller con sus clientes (tabla citas).
class CitasService {
  CitasService({SupabaseClient? client}) : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  static const _columnas = '*, clientes(nombre_completo), talleres(name)';

  /// Citas del taller entre [desde] y [hasta], en orden de hora.
  Future<List<Cita>> delTaller(String tallerId, DateTime desde, DateTime hasta) async {
    final filas = await _supabase
        .from('citas')
        .select(_columnas)
        .eq('taller_id', tallerId)
        .gte('inicio', desde.toUtc().toIso8601String())
        .lt('inicio', hasta.toUtc().toIso8601String())
        .order('inicio');
    return filas.map(Cita.fromJson).toList();
  }

  /// Citas por confirmar que pidieron los clientes (de hoy en adelante).
  Future<List<Cita>> solicitudes(String tallerId) async {
    final filas = await _supabase
        .from('citas')
        .select(_columnas)
        .eq('taller_id', tallerId)
        .eq('estado', 'solicitada')
        .gte('inicio', DateTime.now().toUtc().toIso8601String())
        .order('inicio');
    return filas.map(Cita.fromJson).toList();
  }

  /// Vista del cliente: sus próximas citas en todos los talleres.
  Future<List<Cita>> misProximas() async {
    final usuario = _supabase.auth.currentUser;
    if (usuario == null) return [];
    final filas = await _supabase
        .from('citas')
        .select('*, clientes!inner(nombre_completo, perfil_id), talleres(name)')
        .eq('clientes.perfil_id', usuario.id)
        .inFilter('estado', ['solicitada', 'confirmada'])
        .gte('inicio', DateTime.now().toUtc().toIso8601String())
        .order('inicio')
        .limit(10);
    return filas.map(Cita.fromJson).toList();
  }

  /// El taller agenda una cita (queda confirmada).
  Future<Cita> agendar({
    required String tallerId,
    required String clienteId,
    required TipoCita tipo,
    required DateTime inicio,
    int duracionMin = 30,
    String? pedidoId,
    String? notas,
    String? sastreId,
  }) async {
    final fila = await _supabase
        .from('citas')
        .insert({
          'taller_id': tallerId,
          'cliente_id': clienteId,
          'tipo': tipo.valor,
          'inicio': inicio.toUtc().toIso8601String(),
          'duracion_min': duracionMin,
          'pedido_id': ?pedidoId,
          'sastre_id': ?sastreId,
          if ((notas ?? '').trim().isNotEmpty) 'notas': notas!.trim(),
        })
        .select(_columnas)
        .single();
    return Cita.fromJson(fila);
  }

  /// El cliente pide una cita a un taller (queda por confirmar).
  Future<void> solicitar({
    required String tallerId,
    required TipoCita tipo,
    required DateTime inicio,
    String? notas,
  }) async {
    await _supabase.rpc('solicitar_cita', params: {
      'p_taller_id': tallerId,
      'p_inicio': inicio.toUtc().toIso8601String(),
      'p_tipo': tipo.valor,
      'p_notas': notas,
    });
  }

  Future<void> cambiarEstado(String citaId, EstadoCita estado) async {
    await _supabase.from('citas').update({'estado': estado.valor}).eq('id', citaId);
  }

  Future<void> reprogramar(String citaId, DateTime inicio) async {
    await _supabase.from('citas').update({'inicio': inicio.toUtc().toIso8601String()}).eq('id', citaId);
  }
}
