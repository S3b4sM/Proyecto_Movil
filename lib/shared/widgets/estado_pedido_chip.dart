import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import '../../models/pedido.dart';

/// Color asociado a cada estado del pedido.
Color colorEstado(EstadoPedido estado) => switch (estado) {
      EstadoPedido.pendiente => AppColors.warning,
      EstadoPedido.enProceso => AppColors.info,
      EstadoPedido.terminado => AppColors.success,
      EstadoPedido.entregado => AppColors.textoGris,
    };

/// Punto de color + nombre del estado ("● En proceso").
class EstadoPedidoChip extends StatelessWidget {
  final EstadoPedido estado;

  const EstadoPedidoChip({super.key, required this.estado});

  @override
  Widget build(BuildContext context) {
    final color = colorEstado(estado);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          estado.valor.toUpperCase(),
          style: TextStyle(
            fontSize: 10.5,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

/// Colores según lo cerca que está una entrega (rojo atrasado, ámbar
/// hoy/mañana, verde más adelante).
class ColoresEntrega {
  final Color color;
  final Color fondo;

  const ColoresEntrega._(this.color, this.fondo);

  factory ColoresEntrega.desde(int dias) {
    if (dias < 0) {
      return const ColoresEntrega._(AppColors.danger, AppColors.dangerLight);
    }
    if (dias <= 1) {
      return const ColoresEntrega._(AppColors.warning, AppColors.warningLight);
    }
    return const ColoresEntrega._(AppColors.verde, AppColors.verdeSuave);
  }
}
