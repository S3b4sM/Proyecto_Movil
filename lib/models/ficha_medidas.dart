import '../core/catalogo_medidas.dart';
import '../core/medicion_corporal.dart';

/// Sello de una medida tomada con la cámara.
class SelloCamara {
  final Confianza confianza;
  final DateTime fecha;

  const SelloCamara(this.confianza, this.fecha);

  factory SelloCamara.fromJson(Map<String, dynamic> json) => SelloCamara(
        Confianza.values.asNameMap()[json['confianza']] ?? Confianza.baja,
        DateTime.tryParse(json['fecha']?.toString() ?? '') ?? DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'confianza': confianza.name,
        'fecha': '${fecha.year}-${fecha.month.toString().padLeft(2, '0')}-'
            '${fecha.day.toString().padLeft(2, '0')}',
      };
}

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

  /// Medidas tomadas con la cámara (clave -> sello).
  final Map<String, SelloCamara> camara;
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
    this.camara = const {},
    this.notas,
    this.actualizadoPor,
    required this.updatedAt,
  });

  /// Creates a [FichaMedidas] from a Supabase JSON row.
  factory FichaMedidas.fromJson(Map<String, dynamic> json) {
    final datos = (json['datos'] as Map<String, dynamic>? ?? const {})
        .map((clave, valor) => MapEntry(clave, valor?.toString() ?? ''))
      ..removeWhere((_, valor) => valor.trim().isEmpty);
    final camara = <String, SelloCamara>{
      for (final MapEntry(:key, :value)
          in (json['medidas_camara'] as Map<String, dynamic>? ?? const {}).entries)
        if (value is Map<String, dynamic> && datos.containsKey(key)) key: SelloCamara.fromJson(value),
    };
    return FichaMedidas(
      id: json['id'] as String,
      perfilId: json['perfil_id'] as String?,
      clienteId: json['cliente_id'] as String?,
      nombre: json['nombre'] as String,
      genero: json['genero'] as String? ?? MeasuresCatalog.caballero,
      datos: datos,
      camara: camara,
      notas: json['notas'] as String?,
      actualizadoPor: json['actualizado_por'] as String?,
      updatedAt: DateTime.parse(json['updated_at'] as String).toLocal(),
    );
  }

  bool get esDama => genero == MeasuresCatalog.dama;

  /// Medidas registradas del catálogo de su género más las que creó el
  /// cliente.
  int get registradas =>
      MeasuresCatalog.camposCon(genero, datos.keys).where((m) => datos.containsKey(m.clave)).length;

  int get total => MeasuresCatalog.camposCon(genero, datos.keys).length;
}
