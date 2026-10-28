import '../core/catalogo_medidas.dart';

/// Ficha de medidas (tabla fichas_medidas). Pertenece a la cuenta del
/// cliente ([perfilId]) o a su registro en un taller ([clienteId]).
class FichaMedidas {
  final String id;
  final String? perfilId;
  final String? clienteId;
  final String nombre;

  /// MeasuresCatalog.dama o MeasuresCatalog.caballero.
  final String genero;

  /// Solo las medidas registradas: clave del catálogo -> valor en cm.
  final Map<String, String> datos;
  final String? notas;

  /// Perfil de quien la editó por última vez.
  final String? actualizadoPor;
  final DateTime updatedAt;

  const FichaMedidas({
    required this.id,
    this.perfilId,
    this.clienteId,
    required this.nombre,
    this.genero = MeasuresCatalog.caballero,
    this.datos = const {},
    this.notas,
    this.actualizadoPor,
    required this.updatedAt,
  });

  /// Creates a [FichaMedidas] from a Supabase JSON row.
  factory FichaMedidas.fromJson(Map<String, dynamic> json) {
    final datos = (json['datos'] as Map<String, dynamic>? ?? const {})
        .map((clave, valor) => MapEntry(clave, valor?.toString() ?? ''))
      ..removeWhere((_, valor) => valor.trim().isEmpty);
    return FichaMedidas(
      id: json['id'] as String,
      perfilId: json['perfil_id'] as String?,
      clienteId: json['cliente_id'] as String?,
      nombre: json['nombre'] as String,
      genero: json['genero'] as String? ?? MeasuresCatalog.caballero,
      datos: datos,
      notas: json['notas'] as String?,
      actualizadoPor: json['actualizado_por'] as String?,
      updatedAt: DateTime.parse(json['updated_at'] as String).toLocal(),
    );
  }

  bool get esDama => genero == MeasuresCatalog.dama;

  /// Medidas registradas que pertenecen al catálogo de su género.
  int get registradas =>
      MeasuresCatalog.campos(genero).where((m) => datos.containsKey(m.clave)).length;

  int get total => MeasuresCatalog.campos(genero).length;
}
