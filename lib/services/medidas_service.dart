import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/cliente.dart';
import '../models/ficha_medidas.dart';
import '../models/historial_medida.dart';

/// Acceso a la tabla fichas_medidas. RLS: el cliente gestiona las de su
/// cuenta; el personal de sus talleres las ve y las edita, y crea fichas
/// para clientes sin cuenta.
class MedidasService {
  MedidasService({SupabaseClient? client})
      : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  /// Vista del cliente: las fichas de su cuenta y las que le crearon los
  /// talleres en sus registros. Las más recientes primero.
  Future<List<FichaMedidas>> misFichas() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    final registros = await _supabase
        .from('clientes')
        .select('id')
        .eq('perfil_id', userId);
    final ids = registros.map((r) => r['id'] as String).toList();

    return _consultar([
      'perfil_id.eq.$userId',
      if (ids.isNotEmpty) 'cliente_id.in.(${ids.join(',')})',
    ]);
  }

  /// Vista del taller: las fichas de un cliente (las de su cuenta, si la
  /// tiene, y las de su registro en el taller).
  Future<List<FichaMedidas>> fichasDe(Cliente cliente) {
    return _consultar([
      'cliente_id.eq.${cliente.id}',
      if (cliente.perfilId != null) 'perfil_id.eq.${cliente.perfilId}',
    ]);
  }

  /// Cuántas fichas tiene cada cliente de la lista (id de cliente -> n).
  Future<Map<String, int>> contarPorCliente(List<Cliente> clientes) async {
    if (clientes.isEmpty) return {};
    final ids = clientes.map((c) => c.id).toList();
    final perfiles = [for (final c in clientes) ?c.perfilId];

    final filas = await _supabase
        .from('fichas_medidas')
        .select('perfil_id, cliente_id')
        .or([
          'cliente_id.in.(${ids.join(',')})',
          if (perfiles.isNotEmpty) 'perfil_id.in.(${perfiles.join(',')})',
        ].join(','));

    final conteo = <String, int>{};
    for (final f in filas) {
      for (final c in clientes) {
        final esSuya = f['cliente_id'] == c.id ||
            (c.perfilId != null && f['perfil_id'] == c.perfilId);
        if (esSuya) conteo[c.id] = (conteo[c.id] ?? 0) + 1;
      }
    }
    return conteo;
  }

  /// Crea una ficha. Exactamente uno: [perfilId] (cuenta) o [clienteId]
  /// (registro en el taller).
  Future<FichaMedidas> crear({
    String? perfilId,
    String? clienteId,
    required String nombre,
    required String genero,
    required Map<String, String> datos,
    Map<String, SelloCamara> camara = const {},
    String? notas,
  }) async {
    assert((perfilId == null) != (clienteId == null));
    final data = await _supabase
        .from('fichas_medidas')
        .insert({
          'perfil_id': perfilId,
          'cliente_id': clienteId,
          'nombre': nombre.trim(),
          'genero': genero,
          'datos': datos,
          if (camara.isNotEmpty) 'medidas_camara': _selloJson(camara),
          'notas': _textoONulo(notas),
        })
        .select()
        .single();
    return FichaMedidas.fromJson(data);
  }

  Future<FichaMedidas> actualizar(
    String fichaId, {
    required String nombre,
    required String genero,
    required Map<String, String> datos,
    Map<String, SelloCamara>? camara,
    String? notas,
  }) async {
    final data = await _supabase
        .from('fichas_medidas')
        .update({
          'nombre': nombre.trim(),
          'genero': genero,
          'datos': datos,
          // Sin la migración de la cámara la columna no existe: solo se
          // envía cuando hay sellos que guardar o quitar
          if (camara != null) 'medidas_camara': _selloJson(camara),
          'notas': _textoONulo(notas),
        })
        .eq('id', fichaId)
        .select()
        .maybeSingle();
    if (data == null) {
      throw const PostgrestException(
        message: 'No tienes permiso para editar esta ficha.',
        code: '42501',
      );
    }
    return FichaMedidas.fromJson(data);
  }

  Future<void> eliminar(String fichaId) async {
    final borradas = await _supabase
        .from('fichas_medidas')
        .delete()
        .eq('id', fichaId)
        .select('id');
    if (borradas.isEmpty) {
      throw const PostgrestException(
        message: 'No tienes permiso para eliminar esta ficha.',
        code: '42501',
      );
    }
  }

  /// Valores anteriores de las medidas de estas fichas, del más antiguo al
  /// más reciente.
  Future<List<RegistroMedida>> historial(List<String> fichaIds) async {
    if (fichaIds.isEmpty) return [];
    final data = await _supabase
        .from('historial_medidas')
        .select('ficha_id, clave, valor, de_camara, created_at')
        .inFilter('ficha_id', fichaIds)
        .order('created_at', ascending: true);
    return data.map(RegistroMedida.fromJson).toList();
  }

  static Map<String, dynamic> _selloJson(Map<String, SelloCamara> camara) =>
      camara.map((clave, sello) => MapEntry(clave, sello.toJson()));

  Future<List<FichaMedidas>> _consultar(List<String> condiciones) async {
    final data = await _supabase
        .from('fichas_medidas')
        .select()
        .or(condiciones.join(','))
        .order('updated_at', ascending: false);
    return data.map(FichaMedidas.fromJson).toList();
  }

  static String? _textoONulo(String? valor) {
    final limpio = valor?.trim() ?? '';
    return limpio.isEmpty ? null : limpio;
  }
}
