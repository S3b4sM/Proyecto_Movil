import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/pedido.dart';
import '../models/resena.dart';

/// Pedido del cliente para el inicio: lo que encargó, en qué taller y en
/// qué va.
class PedidoCliente {
  final String id;
  final String encargo;
  final String taller;
  final EstadoPedido estado;
  final DateTime? fechaEntrega;

  const PedidoCliente({
    required this.id,
    required this.encargo,
    required this.taller,
    required this.estado,
    this.fechaEntrega,
  });

  /// Avance del pedido de 0 a 1 según su estado.
  double get avance => (estado.index + 1) / EstadoPedido.values.length;
}

/// Taller para mostrar en el inicio, con su calificación.
class TallerDestacado {
  final String id;
  final String nombre;
  final String? especialidad;
  final String? logoUrl;
  final String? portadaUrl;
  final ResumenCalificacion calificacion;

  const TallerDestacado({
    required this.id,
    required this.nombre,
    this.especialidad,
    this.logoUrl,
    this.portadaUrl,
    this.calificacion = ResumenCalificacion.vacio,
  });
}

/// Datos del inicio del cliente.
class InicioClienteService {
  InicioClienteService({SupabaseClient? client}) : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  /// Primer nombre del usuario ("Ana").
  String get nombre {
    final completo = (_supabase.auth.currentUser?.userMetadata?['full_name'] as String?)?.trim() ?? '';
    if (completo.isEmpty) return '';
    final primero = completo.split(RegExp(r'\s+')).first;
    return primero[0].toUpperCase() + primero.substring(1).toLowerCase();
  }

  /// Pedidos sin entregar del cliente, el de entrega más cercana primero.
  Future<List<PedidoCliente>> pedidosActivos() async {
    final usuario = _supabase.auth.currentUser;
    if (usuario == null) return [];
    final filas = await _supabase
        .from('pedidos')
        .select('id, estado, fecha_entrega, observaciones, clientes!inner(perfil_id), '
            'catalogo_prendas (nombre), talleres (name)')
        .eq('clientes.perfil_id', usuario.id)
        .neq('estado', EstadoPedido.entregado.valor)
        .order('fecha_entrega', ascending: true, nullsFirst: false)
        .limit(10);
    return [
      for (final f in filas)
        PedidoCliente(
          id: f['id'] as String,
          encargo: Pedido.tituloEncargo(
            (f['catalogo_prendas'] as Map<String, dynamic>?)?['nombre'] as String?,
            f['observaciones'] as String?,
          ),
          taller: (f['talleres'] as Map<String, dynamic>?)?['name'] as String? ?? 'Taller',
          estado: EstadoPedido.fromString(f['estado'] as String),
          fechaEntrega: f['fecha_entrega'] == null ? null : DateTime.parse(f['fecha_entrega'] as String),
        ),
    ];
  }

  /// Talleres mejor calificados (los que tienen reseñas primero).
  Future<List<TallerDestacado>> talleresDestacados({int limite = 8}) async {
    final filas = await _supabase
        .from('talleres')
        .select('id, name, specialty, logo_url, banner_url')
        .limit(40);
    var resumenes = <String, ResumenCalificacion>{};
    try {
      final r = await _supabase
          .from('resumen_talleres')
          .select()
          .inFilter('taller_id', [for (final f in filas) f['id'] as String]);
      resumenes = {for (final f in r) f['taller_id'] as String: ResumenCalificacion.fromJson(f)};
    } catch (_) {
      // Sin la migración de reseñas se muestran sin estrellas
    }
    final talleres = [
      for (final f in filas)
        TallerDestacado(
          id: f['id'] as String,
          nombre: f['name'] as String? ?? 'Taller',
          especialidad: f['specialty'] as String?,
          logoUrl: f['logo_url'] as String?,
          portadaUrl: f['banner_url'] as String?,
          calificacion: resumenes[f['id']] ?? ResumenCalificacion.vacio,
        ),
    ]..sort((a, b) {
        final porNota = b.calificacion.promedio.compareTo(a.calificacion.promedio);
        return porNota != 0 ? porNota : b.calificacion.total.compareTo(a.calificacion.total);
      });
    return talleres.take(limite).toList();
  }
}
