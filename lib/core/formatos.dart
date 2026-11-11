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

/// "$350.000" (pesos, sin decimales, separador de miles con punto).
String moneda(double valor) {
  final entero = valor.round().abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < entero.length; i++) {
    if (i > 0 && (entero.length - i) % 3 == 0) buffer.write('.');
    buffer.write(entero[i]);
  }
  return '${valor < 0 ? '-' : ''}\$$buffer';
}

/// "09:05"
String horaCorta(DateTime fecha) =>
    '${fecha.hour.toString().padLeft(2, '0')}:${fecha.minute.toString().padLeft(2, '0')}';

/// Hora para listas de chat: "09:05" hoy, "Ayer", el día de la semana
/// en los últimos 7 días, o "26 oct".
String fechaChat(DateTime fecha, DateTime ahora) {
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  final dia = DateTime(fecha.year, fecha.month, fecha.day);
  final diferencia = hoy.difference(dia).inDays;
  if (diferencia <= 0) return horaCorta(fecha);
  if (diferencia == 1) return 'Ayer';
  if (diferencia < 7) {
    final nombre = _dias[fecha.weekday - 1];
    return '${nombre[0].toUpperCase()}${nombre.substring(1)}';
  }
  return fechaCorta(fecha);
}

/// "14 de marzo de 2026"
String fechaConAnio(DateTime fecha) =>
    '${fecha.day} de ${_mesesLargos[fecha.month - 1]} de ${fecha.year}';

/// Hora en formato de 12 horas: "9:05 a. m.", "12:08 p. m."
String hora12(DateTime fecha) {
  final h = fecha.hour % 12 == 0 ? 12 : fecha.hour % 12;
  final sufijo = fecha.hour < 12 ? 'a. m.' : 'p. m.';
  return '$h:${fecha.minute.toString().padLeft(2, '0')} $sufijo';
}

/// Hora para la lista de chats: "9:05 a. m." hoy, "Ayer", el día de la
/// semana en los últimos 7 días, o "26 oct".
String horaLista(DateTime fecha, DateTime ahora) {
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  final dia = DateTime(fecha.year, fecha.month, fecha.day);
  if (hoy.difference(dia).inDays <= 0) return hora12(fecha);
  return fechaChat(fecha, ahora);
}

/// Separador de día en una conversación: "Hoy", "Ayer", "Lunes 26 oct"
String diaConversacion(DateTime fecha, DateTime ahora) {
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  final dia = DateTime(fecha.year, fecha.month, fecha.day);
  final diferencia = hoy.difference(dia).inDays;
  if (diferencia <= 0) return 'Hoy';
  if (diferencia == 1) return 'Ayer';
  final nombre = _dias[fecha.weekday - 1];
  return '${nombre[0].toUpperCase()}${nombre.substring(1)} ${fechaCorta(fecha)}';
}

/// Primer día que se puede elegir como entrega con [dias] de anticipación.
DateTime primeraFechaEntrega(int dias, {DateTime? hoy}) {
  final ahora = hoy ?? DateTime.now();
  return DateTime(ahora.year, ahora.month, ahora.day + dias);
}

/// "Desde hoy", "1 día de anticipación", "5 días de anticipación".
String textoAnticipacion(int dias) => switch (dias) {
      0 => 'Recibe pedidos para entrega desde hoy',
      1 => 'Mínimo 1 día de anticipación',
      _ => 'Mínimo $dias días de anticipación',
    };
