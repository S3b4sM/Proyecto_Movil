import 'package:flutter/material.dart';

/// Para qué es la cita.
enum TipoCita {
  medidas('medidas', 'Toma de medidas', Icons.straighten_rounded),
  prueba('prueba', 'Prueba de prenda', Icons.checkroom_rounded),
  entrega('entrega', 'Entrega', Icons.shopping_bag_outlined),
  otra('otra', 'Otra cita', Icons.event_note_rounded);

  const TipoCita(this.valor, this.etiqueta, this.icono);
  final String valor;
  final String etiqueta;
  final IconData icono;

  static TipoCita fromString(String? valor) =>
      TipoCita.values.firstWhere((t) => t.valor == valor, orElse: () => TipoCita.otra);
}

/// En qué va la cita.
enum EstadoCita {
  solicitada('solicitada', 'Por confirmar'),
  confirmada('confirmada', 'Confirmada'),
  realizada('realizada', 'Realizada'),
  cancelada('cancelada', 'Cancelada');

  const EstadoCita(this.valor, this.etiqueta);
  final String valor;
  final String etiqueta;

  static EstadoCita fromString(String? valor) =>
      EstadoCita.values.firstWhere((e) => e.valor == valor, orElse: () => EstadoCita.confirmada);
}

/// Cita del taller con un cliente (tabla citas).
class Cita {
  final String id;
  final String tallerId;
  final String clienteId;
  final String? pedidoId;
  final TipoCita tipo;
  final DateTime inicio;
  final int duracionMin;
  final String? notas;
  final EstadoCita estado;
  final bool creadaPorCliente;

  /// Quién del taller atiende la cita (opcional).
  final String? sastreId;

  /// Nombres cuando la consulta los incluye.
  final String? clienteNombre;
  final String? tallerNombre;

  const Cita({
    required this.id,
    required this.tallerId,
    required this.clienteId,
    this.pedidoId,
    required this.tipo,
    required this.inicio,
    this.duracionMin = 30,
    this.notas,
    this.estado = EstadoCita.confirmada,
    this.creadaPorCliente = false,
    this.sastreId,
    this.clienteNombre,
    this.tallerNombre,
  });

  factory Cita.fromJson(Map<String, dynamic> json) {
    return Cita(
      id: json['id'] as String,
      tallerId: json['taller_id'] as String,
      clienteId: json['cliente_id'] as String,
      pedidoId: json['pedido_id'] as String?,
      tipo: TipoCita.fromString(json['tipo'] as String?),
      inicio: DateTime.parse(json['inicio'] as String).toLocal(),
      duracionMin: (json['duracion_min'] as num?)?.toInt() ?? 30,
      notas: json['notas'] as String?,
      estado: EstadoCita.fromString(json['estado'] as String?),
      creadaPorCliente: json['creada_por'] == 'cliente',
      sastreId: json['sastre_id'] as String?,
      clienteNombre: (json['clientes'] as Map<String, dynamic>?)?['nombre_completo'] as String?,
      tallerNombre: (json['talleres'] as Map<String, dynamic>?)?['name'] as String?,
    );
  }

  DateTime get fin => inicio.add(Duration(minutes: duracionMin));

  /// Cuenta en la agenda (las canceladas se ven tachadas aparte).
  bool get activa => estado == EstadoCita.solicitada || estado == EstadoCita.confirmada;

  bool esDelDia(DateTime dia) => inicio.year == dia.year && inicio.month == dia.month && inicio.day == dia.day;
}
