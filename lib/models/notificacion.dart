import 'package:flutter/material.dart';

/// Aviso para un usuario (tabla notificaciones). Los crea la base de datos
/// cuando pasa algo: solicitud o pedido nuevo, cambio de estado o de
/// entrega, mensaje, reseña o cita.
class Notificacion {
  final String id;
  final String tipo;
  final String titulo;
  final String cuerpo;
  final String? tallerId;
  final String? pedidoId;
  final String? citaId;
  final String? conversacionId;
  final bool leida;
  final DateTime fecha;

  const Notificacion({
    required this.id,
    required this.tipo,
    required this.titulo,
    this.cuerpo = '',
    this.tallerId,
    this.pedidoId,
    this.citaId,
    this.conversacionId,
    this.leida = false,
    required this.fecha,
  });

  factory Notificacion.fromJson(Map<String, dynamic> json) {
    return Notificacion(
      id: json['id'] as String,
      tipo: json['tipo'] as String? ?? '',
      titulo: json['titulo'] as String? ?? '',
      cuerpo: json['cuerpo'] as String? ?? '',
      tallerId: json['taller_id'] as String?,
      pedidoId: json['pedido_id'] as String?,
      citaId: json['cita_id'] as String?,
      conversacionId: json['conversacion_id'] as String?,
      leida: json['leida'] as bool? ?? false,
      fecha: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }

  IconData get icono => switch (tipo) {
        'solicitud' => Icons.add_task_rounded,
        'pedido' => Icons.content_cut_rounded,
        'estado' => Icons.auto_awesome_rounded,
        'entrega' => Icons.event_available_rounded,
        'mensaje' => Icons.chat_bubble_outline_rounded,
        'resena' => Icons.star_outline_rounded,
        'cita' => Icons.calendar_month_outlined,
        _ => Icons.notifications_none_rounded,
      };
}
