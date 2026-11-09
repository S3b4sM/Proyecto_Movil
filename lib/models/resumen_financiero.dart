/// Resumen devengado: el ingreso se reconoce cuando el pedido se termina.
class ResumenFinanciero {
  final double ingresos;
  final double gastos;
  final int terminados;

  const ResumenFinanciero({
    this.ingresos = 0,
    this.gastos = 0,
    this.terminados = 0,
  });

  double get balance => ingresos - gastos;

  static String comparacion(double actual, double anterior) {
    if (anterior == 0) {
      return actual == 0
          ? 'Sin cambios respecto al mes anterior'
          : 'Sin base de comparación';
    }
    final cambio = (actual - anterior) / anterior.abs() * 100;
    if (cambio.abs() < 0.05) return 'Sin cambios respecto al mes anterior';
    return '${cambio.abs().toStringAsFixed(1).replaceAll('.', ',')}% ${cambio > 0 ? 'más' : 'menos'} que el mes anterior';
  }

  // Los meses financieros usan la zona de Colombia (UTC−5).
  static DateTime inicioMesUtc(DateTime mes) =>
      DateTime.utc(mes.year, mes.month, 1, 5);
}
