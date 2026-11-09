import '../lib/models/resumen_financiero.dart';

void main() {
  void verificar(bool condicion, String caso) {
    if (!condicion) throw StateError(caso);
  }

  verificar(const ResumenFinanciero(ingresos: 170000, gastos: 20000).balance == 150000,
    'El balance descuenta gastos');
  verificar(ResumenFinanciero.comparacion(150, 100).startsWith('50,0% más'),
    'Crecimiento mensual');
  verificar(ResumenFinanciero.comparacion(50, 100).startsWith('50,0% menos'),
    'Disminución mensual');
  verificar(ResumenFinanciero.comparacion(0, 100).startsWith('100,0% menos'),
    'Mes sin ingresos después de mes con actividad');
  verificar(ResumenFinanciero.comparacion(100, 0) == 'Sin base de comparación',
    'No dividir entre cero');
  verificar(ResumenFinanciero.comparacion(0, 0).startsWith('Sin cambios'),
    'Ambos meses vacíos');
  verificar(ResumenFinanciero.comparacion(-50, -100).startsWith('50,0% más'),
    'Mejora de un balance negativo');
  verificar(ResumenFinanciero.inicioMesUtc(DateTime(2026, 11)) ==
    DateTime.utc(2026, 11, 1, 5), 'Límite mensual en Colombia');
  verificar(ResumenFinanciero.inicioMesUtc(DateTime(2026, 13)) ==
    DateTime.utc(2027, 1, 1, 5), 'Cambio de año');
  print('9 verificaciones del resumen mensual correctas.');
}
