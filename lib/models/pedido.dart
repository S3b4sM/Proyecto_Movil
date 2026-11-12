/// Estados de un pedido (enum estado_pedido de la base de datos).
enum EstadoPedido {
  pendiente('Pendiente'),
  enProceso('En proceso'),
  terminado('Terminado'),
  entregado('Entregado');

  const EstadoPedido(this.valor);

  /// Texto tal como se guarda en la base de datos.
  final String valor;

  static EstadoPedido fromString(String valor) {
    return EstadoPedido.values.firstWhere(
      (e) => e.valor == valor,
      orElse: () => EstadoPedido.pendiente,
    );
  }

  /// Siguiente paso del flujo, o null si ya se entregó.
  EstadoPedido? get siguiente {
    final i = index + 1;
    return i < EstadoPedido.values.length ? EstadoPedido.values[i] : null;
  }
}

/// Pedido de confección (tabla pedidos), con los nombres del cliente y
/// la prenda cuando la consulta los incluye.
class Pedido {
  final String id;
  final String tallerId;
  final String clienteId;
  final String? prendaId;
  final EstadoPedido estado;
  final double precioTotal;
  final DateTime? fechaEntrega;
  final String? observaciones;
  final DateTime createdAt;
  final String? clienteNombre;
  final String? prendaNombre;

  /// Quién del taller hace el trabajo (recepción o el admin lo asignan).
  final String? sastreId;

  const Pedido({
    required this.id,
    required this.tallerId,
    required this.clienteId,
    this.prendaId,
    this.estado = EstadoPedido.pendiente,
    this.precioTotal = 0,
    this.fechaEntrega,
    this.observaciones,
    required this.createdAt,
    this.clienteNombre,
    this.prendaNombre,
    this.sastreId,
  });

  /// Creates a [Pedido] from a Supabase JSON row (con `clientes` y
  /// `catalogo_prendas` embebidos opcionalmente).
  factory Pedido.fromJson(Map<String, dynamic> json) {
    final cliente = json['clientes'] as Map<String, dynamic>?;
    final prenda = json['catalogo_prendas'] as Map<String, dynamic>?;
    final fecha = json['fecha_entrega'] as String?;

    return Pedido(
      id: json['id'] as String,
      tallerId: json['taller_id'] as String,
      clienteId: json['cliente_id'] as String,
      prendaId: json['prenda_id'] as String?,
      estado: EstadoPedido.fromString(json['estado'] as String),
      precioTotal: (json['precio_total'] as num?)?.toDouble() ?? 0,
      fechaEntrega: fecha == null ? null : DateTime.parse(fecha),
      observaciones: json['observaciones'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      clienteNombre: cliente?['nombre_completo'] as String?,
      prendaNombre: prenda?['nombre'] as String?,
      sastreId: json['sastre_id'] as String?,
    );
  }

  bool get activo => estado != EstadoPedido.entregado;

  /// Lo que le mandaron a hacer al taller, para usarlo como título.
  String get encargo => tituloEncargo(prendaNombre, observaciones);

  /// Título del encargo: la prenda del catálogo o, en las solicitudes del
  /// cliente (sin prenda), la primera frase de su descripción.
  static String tituloEncargo(String? prenda, String? descripcion) {
    final nombre = prenda?.trim() ?? '';
    if (nombre.isNotEmpty) return nombre;
    final texto = descripcion?.trim() ?? '';
    if (texto.isEmpty) return 'Pedido personalizado';
    final primera = texto.split(RegExp(r'[\n.!?]')).firstWhere((f) => f.trim().isNotEmpty, orElse: () => texto).trim();
    final corta = primera.length > 60 ? '${primera.substring(0, 57).trimRight()}…' : primera;
    return corta[0].toUpperCase() + corta.substring(1);
  }

  /// La descripción completa vale la pena mostrarla aparte cuando dice más
  /// que el título.
  bool get tieneDetalleEncargo {
    final texto = observaciones?.trim() ?? '';
    return texto.isNotEmpty && texto.toLowerCase() != encargo.toLowerCase();
  }

  /// Días que faltan para la entrega respecto a [hoy] (negativo si está
  /// atrasado), o null si no tiene fecha.
  int? diasParaEntrega(DateTime hoy) {
    final fecha = fechaEntrega;
    if (fecha == null) return null;
    final inicioHoy = DateTime(hoy.year, hoy.month, hoy.day);
    final inicioEntrega = DateTime(fecha.year, fecha.month, fecha.day);
    return inicioEntrega.difference(inicioHoy).inDays;
  }
}
