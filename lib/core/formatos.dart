// Formatos de texto en español para fechas y saludos (sin dependencias).

const _meses = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun',
  'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
];

const _mesesLargos = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
  'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];

const _dias = [
  'lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo',
];

/// "28 oct"
String fechaCorta(DateTime fecha) => '${fecha.day} ${_meses[fecha.month - 1]}';

/// "Lunes, 26 de octubre"
String fechaLarga(DateTime fecha) {
  final dia = _dias[fecha.weekday - 1];
  return '${dia[0].toUpperCase()}${dia.substring(1)}, '
      '${fecha.day} de ${_mesesLargos[fecha.month - 1]}';
}

/// "Buenos días" / "Buenas tardes" / "Buenas noches"
String saludo(DateTime ahora) {
  if (ahora.hour < 12) return 'Buenos días';
  if (ahora.hour < 19) return 'Buenas tardes';
  return 'Buenas noches';
}

/// Texto relativo para una entrega: "Hoy", "Mañana", "En 3 días",
/// "Atrasado 2 días".
String textoEntrega(int dias) {
  if (dias == 0) return 'Hoy';
  if (dias == 1) return 'Mañana';
  if (dias == -1) return 'Atrasado 1 día';
  if (dias < 0) return 'Atrasado ${-dias} días';
  return 'En $dias días';
}
