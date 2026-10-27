/// Tipo de pago (enum tipo_pago de la base de datos).
enum TipoPago {
  abono('abono', 'Abono'),
  pagoFinal('pago_final', 'Pago final');

  const TipoPago(this.valor, this.etiqueta);

  final String valor;
  final String etiqueta;

  static TipoPago fromString(String valor) => TipoPago.values
      .firstWhere((t) => t.valor == valor, orElse: () => TipoPago.abono);
}

/// Medio de pago (enum metodo_pago de la base de datos).
enum MetodoPago {
  efectivo('efectivo', 'Efectivo'),
  transferencia('transferencia', 'Transferencia'),
  tarjeta('tarjeta', 'Tarjeta'),
  otro('otro', 'Otro');

  const MetodoPago(this.valor, this.etiqueta);

  final String valor;
  final String etiqueta;

  static MetodoPago fromString(String valor) => MetodoPago.values
      .firstWhere((m) => m.valor == valor, orElse: () => MetodoPago.otro);
}

/// Pago registrado sobre un pedido (tabla pagos).
class Pago {
  final String id;
  final String pedidoId;
  final double monto;
  final TipoPago tipo;
  final MetodoPago metodo;
  final DateTime createdAt;

  const Pago({
    required this.id,
    required this.pedidoId,
    required this.monto,
    this.tipo = TipoPago.abono,
    this.metodo = MetodoPago.efectivo,
    required this.createdAt,
  });

  /// Creates a [Pago] from a Supabase JSON row.
  factory Pago.fromJson(Map<String, dynamic> json) {
    return Pago(
      id: json['id'] as String,
      pedidoId: json['pedido_id'] as String,
      monto: (json['monto'] as num).toDouble(),
      tipo: TipoPago.fromString(json['tipo'] as String),
      metodo: MetodoPago.fromString(json['metodo'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
