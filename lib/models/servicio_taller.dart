/// Servicio que ofrece un taller (tabla servicios_taller).
class ServicioTaller {
  final String id;
  final String tallerId;
  final String nombre;
  final String? descripcion;

  /// Precio de referencia "desde", o null si es a convenir.
  final double? precioDesde;

  /// Tiempo aproximado, por ejemplo "15 días".
  final String? duracion;
  final int orden;

  const ServicioTaller({
    required this.id,
    required this.tallerId,
    required this.nombre,
    this.descripcion,
    this.precioDesde,
    this.duracion,
    this.orden = 0,
  });

  /// Creates a [ServicioTaller] from a Supabase JSON row.
  factory ServicioTaller.fromJson(Map<String, dynamic> json) {
    return ServicioTaller(
      id: json['id'] as String,
      tallerId: json['taller_id'] as String,
      nombre: json['nombre'] as String,
      descripcion: json['descripcion'] as String?,
      precioDesde: (json['precio_desde'] as num?)?.toDouble(),
      duracion: json['duracion'] as String?,
      orden: json['orden'] as int? ?? 0,
    );
  }
}
