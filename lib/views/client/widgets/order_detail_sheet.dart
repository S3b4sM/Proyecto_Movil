import 'package:flutter/material.dart';
import '../../../core/app_colors.dart';
import '../../../shared/widgets/resenas_widgets.dart';

/// Utilidades compartidas para mostrar pedidos (fechas, etapas y progreso).
class OrderUtils {
  OrderUtils._();

  static const List<String> meses = [
    'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun',
    'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic',
  ];

  /// Etapas del proceso de confección (en orden)
  static const List<String> etapas = [
    'Pendiente',
    'Toma de medidas',
    'En Proceso',
    'En Confección',
    'Listo para entrega',
  ];

  static String formatearFecha(DateTime fecha) =>
      '${fecha.day.toString().padLeft(2, '0')} ${meses[fecha.month - 1]} ${fecha.year}';

  static int diasRestantes(DateTime fecha) {
    final hoy = DateTime.now();
    final hoySinHora = DateTime(hoy.year, hoy.month, hoy.day);
    return DateTime(fecha.year, fecha.month, fecha.day).difference(hoySinHora).inDays;
  }

  static String textoDias(DateTime fecha) {
    final dias = diasRestantes(fecha);
    if (dias < 0) return 'Retrasado ${-dias} ${-dias == 1 ? 'día' : 'días'}';
    if (dias == 0) return 'Entrega hoy';
    if (dias == 1) return 'Entrega mañana';
    return 'En $dias días';
  }

  /// Índice de la etapa actual; un pedido entregado completa todas las etapas.
  static int etapaActual(String estado) =>
      estado == 'Entregado' ? etapas.length : etapas.indexOf(estado);

  static double progreso(String estado) {
    final i = etapaActual(estado);
    if (i < 0) return 0.1;
    return ((i + 1) / etapas.length).clamp(0.0, 1.0);
  }
}

/// Chip de color con el estado de un pedido.
class EstadoChip extends StatelessWidget {
  final String estado;

  const EstadoChip(this.estado, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.estadoFondo(estado),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        estado,
        style: TextStyle(
          color: AppColors.estado(estado),
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// Muestra el detalle de un pedido con su seguimiento por etapas.
/// [onChat] abre el chat con el taller; [onVerPedidos] (opcional) lleva a Mis pedidos.
/// [onCalificado] se llama cuando el cliente califica el pedido (si está
/// entregado y trae 'pedidoId').
void showOrderDetailSheet(
  BuildContext context,
  Map<String, dynamic> pedido, {
  VoidCallback? onChat,
  VoidCallback? onVerPedidos,
  VoidCallback? onCalificado,
}) {
  final estado = pedido['estado'] as String;
  final entregado = estado == 'Entregado';
  final etapaActual = OrderUtils.etapaActual(estado);
  final fecha = pedido['fechaEntrega'] as DateTime;
  final etapas = OrderUtils.etapas;

  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetHandle(),
              Row(
                children: [
                  Text(
                    pedido['id'] as String,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textGrey,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const Spacer(),
                  EstadoChip(estado),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                pedido['prenda'] as String,
                style: const TextStyle(
                  fontFamily: 'Cormorant',
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                pedido['tipo'] as String,
                style: const TextStyle(fontSize: 13, color: AppColors.textGrey),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.bgColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    _detalleFila(Icons.storefront_outlined, 'Taller', pedido['taller'] as String),
                    const SizedBox(height: 10),
                    _detalleFila(
                      Icons.event_outlined,
                      entregado ? 'Entregado el' : 'Entrega estimada',
                      entregado
                          ? OrderUtils.formatearFecha(fecha)
                          : '${OrderUtils.formatearFecha(fecha)} · ${OrderUtils.textoDias(fecha)}',
                    ),
                    const SizedBox(height: 10),
                    _detalleFila(Icons.payments_outlined, 'Costo', pedido['costo'] as String),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Seguimiento',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 12),
              ...List.generate(etapas.length, (i) {
                final completada = i <= etapaActual;
                final esActual = i == etapaActual;
                final esUltima = i == etapas.length - 1;
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Column(
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: completada ? AppColors.primaryGreen : Colors.white,
                              border: Border.all(
                                color: completada ? AppColors.primaryGreen : AppColors.borderColor,
                                width: 2,
                              ),
                            ),
                            child: completada
                                ? const Icon(Icons.check, size: 13, color: Colors.white)
                                : null,
                          ),
                          if (!esUltima)
                            Expanded(
                              child: Container(
                                width: 2,
                                color: i < etapaActual
                                    ? AppColors.primaryGreen
                                    : AppColors.borderColor,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(bottom: esUltima ? 0 : 18, top: 2),
                          child: Text(
                            etapas[i],
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: esActual ? FontWeight.bold : FontWeight.w500,
                              color: completada ? AppColors.textDark : AppColors.textGrey,
                            ),
                          ),
                        ),
                      ),
                      if (esActual)
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Text(
                            'Etapa actual',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.accentGreen,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              }),
              if (entregado && pedido['pedidoId'] != null) ...[
                const SizedBox(height: 22),
                const Text(
                  'Calificación',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 10),
                ResenasDelPedido(
                  pedidoId: pedido['pedidoId'] as String,
                  soyTaller: false,
                  nombreOtro: pedido['taller'] as String,
                  onCambio: onCalificado,
                ),
              ],
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        onChat?.call();
                      },
                      icon: const Icon(Icons.chat_bubble_outline, size: 18),
                      label: const Text('Escribir al taller'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryGreen,
                        side: const BorderSide(color: AppColors.primaryGreen),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  if (onVerPedidos != null) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          onVerPedidos();
                        },
                        icon: const Icon(Icons.receipt_long_outlined, size: 18),
                        label: const Text('Mis pedidos'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryGreen,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

Widget _detalleFila(IconData icono, String etiqueta, String valor) {
  return Row(
    children: [
      Icon(icono, size: 18, color: AppColors.textGrey),
      const SizedBox(width: 10),
      Text(etiqueta, style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey)),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          valor,
          textAlign: TextAlign.right,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textDark,
          ),
        ),
      ),
    ],
  );
}

/// Barra superior de arrastre para las hojas inferiores.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: AppColors.borderColor,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }
}
