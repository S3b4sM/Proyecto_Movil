/// Prenda o servicio del catálogo de un taller (tabla catalogo_prendas).
class Prenda {
  final String id;
  final String tallerId;
  final String nombre;
  final String? tipo;
  final String? descripcion;
  final double precioBase;
  final String? imagenUrl;
  final bool activo;

  /// Quién subió el trabajo al catálogo (perfil).
  final String? creadoPor;

  const Prenda({
    required this.id,
    required this.tallerId,
    required this.nombre,
    this.tipo,
    this.descripcion,
    this.precioBase = 0,
    this.imagenUrl,
    this.activo = true,
    this.creadoPor,
  });

  /// Creates a [Prenda] from a Supabase JSON row.
  factory Prenda.fromJson(Map<String, dynamic> json) {
    return Prenda(
      id: json['id'] as String,
      tallerId: json['taller_id'] as String,
      nombre: json['nombre'] as String,
      tipo: json['tipo'] as String?,
      descripcion: json['descripcion'] as String?,
      precioBase: (json['precio_base'] as num?)?.toDouble() ?? 0,
      imagenUrl: json['imagen_url'] as String?,
      activo: json['activo'] as bool? ?? true,
      creadoPor: json['creado_por'] as String?,
    );
  }
}
