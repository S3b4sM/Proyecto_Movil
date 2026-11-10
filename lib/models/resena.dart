/// Quién escribe la reseña: el cliente (califica al taller) o el taller
/// (califica al cliente).
enum AutorResena {
  cliente,
  taller;

  static AutorResena fromString(String valor) => valor == 'taller' ? taller : cliente;
}

/// Calificación de un pedido entregado (tabla resenas).
class Resena {
  final String id;
  final String pedidoId;
  final String tallerId;
  final String clienteId;
  final AutorResena autor;
  final String autorNombre;
  final int calificacion;
  final String? comentario;
  final List<String> etiquetas;
  final DateTime fecha;

  const Resena({
    required this.id,
    required this.pedidoId,
    required this.tallerId,
    required this.clienteId,
    required this.autor,
    required this.autorNombre,
    required this.calificacion,
    this.comentario,
    this.etiquetas = const [],
    required this.fecha,
  });

  factory Resena.fromJson(Map<String, dynamic> json) {
    return Resena(
      id: json['id'] as String,
      pedidoId: json['pedido_id'] as String,
      tallerId: json['taller_id'] as String,
      clienteId: json['cliente_id'] as String,
      autor: AutorResena.fromString(json['autor'] as String),
      autorNombre: json['autor_nombre'] as String? ?? '',
      calificacion: (json['calificacion'] as num).toInt(),
      comentario: json['comentario'] as String?,
      etiquetas: (json['etiquetas'] as List?)?.map((e) => '$e').toList() ?? const [],
      fecha: DateTime.parse((json['updated_at'] ?? json['created_at']) as String).toLocal(),
    );
  }

  /// Etiquetas rápidas que se ofrecen al calificar a cada lado.
  static const etiquetasParaTaller = [
    'Puntual',
    'Excelentes acabados',
    'Respetó mis medidas',
    'Buen trato',
    'Buen precio',
    'Buena comunicación',
  ];

  static const etiquetasParaCliente = [
    'Pagó a tiempo',
    'Recogió puntual',
    'Medidas claras',
    'Buena comunicación',
    'Amable',
    'Lo recomiendo',
  ];
}

/// Promedio de calificaciones y cuántas hay de cada estrella.
class ResumenCalificacion {
  final double promedio;
  final int total;

  /// Cantidad por estrellas: índice 0 = 1 estrella ... 4 = 5 estrellas.
  final List<int> porEstrellas;

  const ResumenCalificacion({required this.promedio, required this.total, this.porEstrellas = const []});

  static const vacio = ResumenCalificacion(promedio: 0, total: 0);

  factory ResumenCalificacion.fromJson(Map<String, dynamic> json) {
    int n(String c) => (json[c] as num?)?.toInt() ?? 0;
    return ResumenCalificacion(
      promedio: (json['promedio'] as num?)?.toDouble() ?? 0,
      total: n('total'),
      porEstrellas: json.containsKey('cinco') ? [n('una'), n('dos'), n('tres'), n('cuatro'), n('cinco')] : const [],
    );
  }

  /// Calcula el resumen de una lista de reseñas ya cargada.
  factory ResumenCalificacion.de(Iterable<Resena> resenas) {
    final lista = resenas.toList();
    if (lista.isEmpty) return vacio;
    final suma = lista.fold<int>(0, (s, r) => s + r.calificacion);
    return ResumenCalificacion(
      promedio: (suma / lista.length * 10).round() / 10,
      total: lista.length,
      porEstrellas: [for (var e = 1; e <= 5; e++) lista.where((r) => r.calificacion == e).length],
    );
  }

  bool get vacia => total == 0;

  /// "4,6" con coma decimal.
  String get texto => promedio.toStringAsFixed(1).replaceAll('.', ',');
}
