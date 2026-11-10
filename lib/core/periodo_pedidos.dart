import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Opciones del filtro de fecha de los pedidos.
enum TipoPeriodo {
  dosMeses('Últimos 2 meses'),
  semana('Últimos 7 días'),
  mes('Este mes'),
  rango('Elegir fechas'),
  todo('Todos');

  const TipoPeriodo(this.etiqueta);
  final String etiqueta;
}

/// Periodo de creación de los pedidos que se cargan. Por defecto los de
/// los últimos 2 meses, para no cargar todo el historial; los pedidos que
/// siguen activos (no entregados) se cargan siempre, sean de cuando sean.
class PeriodoPedidos {
  final TipoPeriodo tipo;

  /// Solo para [TipoPeriodo.rango].
  final DateTimeRange? rango;

  const PeriodoPedidos([this.tipo = TipoPeriodo.dosMeses, this.rango]);

  PeriodoPedidos.rango(DateTimeRange this.rango) : tipo = TipoPeriodo.rango;

  /// Inicio del periodo (incluido), o null si no tiene límite.
  DateTime? desde(DateTime hoy) {
    final dia = DateTime(hoy.year, hoy.month, hoy.day);
    return switch (tipo) {
      TipoPeriodo.dosMeses => DateTime(dia.year, dia.month - 2, dia.day),
      TipoPeriodo.semana => dia.subtract(const Duration(days: 6)),
      TipoPeriodo.mes => DateTime(dia.year, dia.month),
      TipoPeriodo.rango => rango!.start,
      TipoPeriodo.todo => null,
    };
  }

  /// Fin del periodo (excluido): el día siguiente al último día elegido.
  DateTime? hasta() {
    if (tipo != TipoPeriodo.rango) return null;
    final fin = rango!.end;
    return DateTime(fin.year, fin.month, fin.day + 1);
  }

  /// En "últimos 2 meses" también entran los pedidos activos más viejos.
  bool get incluyeActivos => tipo == TipoPeriodo.dosMeses;

  /// Texto del periodo para los mensajes ("No hay pedidos en ...").
  String etiqueta() {
    if (tipo != TipoPeriodo.rango) return tipo.etiqueta;
    String f(DateTime d) => '${d.day}/${d.month}/${d.year % 100}';
    return '${f(rango!.start)} – ${f(rango!.end)}';
  }

  /// Texto corto para el botón del filtro, que comparte la fila con el
  /// buscador.
  String etiquetaCorta() => switch (tipo) {
        TipoPeriodo.dosMeses => '2 meses',
        TipoPeriodo.semana => '7 días',
        TipoPeriodo.mes => 'Este mes',
        TipoPeriodo.todo => 'Todos',
        TipoPeriodo.rango => '${rango!.start.day}/${rango!.start.month}–${rango!.end.day}/${rango!.end.month}',
      };

  /// Agrega a la consulta de pedidos el filtro de fecha de creación.
  PostgrestFilterBuilder<T> aplicar<T>(PostgrestFilterBuilder<T> consulta, {DateTime? hoy}) {
    final inicio = desde(hoy ?? DateTime.now());
    final fin = hasta();
    var q = consulta;
    if (inicio != null) {
      final iso = inicio.toUtc().toIso8601String();
      q = incluyeActivos ? q.or('created_at.gte.$iso,estado.neq.Entregado') : q.gte('created_at', iso);
    }
    if (fin != null) q = q.lt('created_at', fin.toUtc().toIso8601String());
    return q;
  }

  /// true si un pedido creado en [creado] (con [estado]) entra en el
  /// periodo; para filtrar listas que ya están cargadas.
  bool contiene(DateTime creado, String estado, {DateTime? hoy}) {
    final inicio = desde(hoy ?? DateTime.now());
    final fin = hasta();
    if (incluyeActivos && estado != 'Entregado') return true;
    if (inicio != null && creado.isBefore(inicio)) return false;
    if (fin != null && !creado.isBefore(fin)) return false;
    return true;
  }
}
