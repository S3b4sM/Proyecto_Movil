/// Texto en minúsculas y sin tildes, para buscar sin importar cómo se
/// escribió: "José Pérez" -> "jose perez".
String normalizarTexto(String texto) {
  const conTilde = 'áàäâãéèëêíìïîóòöôõúùüûñç';
  const sinTilde = 'aaaaaeeeeiiiiooooouuuunc';
  final minusculas = texto.toLowerCase().trim();
  final buffer = StringBuffer();
  for (final letra in minusculas.split('')) {
    final i = conTilde.indexOf(letra);
    buffer.write(i < 0 ? letra : sinTilde[i]);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ');
}

/// true si [consulta] está vacía o si cada palabra de la consulta aparece
/// en alguno de los [campos] ("ana gom" encuentra a "Ana María Gómez").
bool coincideBusqueda(String consulta, Iterable<String?> campos) {
  final palabras = normalizarTexto(consulta).split(' ').where((p) => p.isNotEmpty);
  if (palabras.isEmpty) return true;
  final texto = normalizarTexto(campos.whereType<String>().join(' '));
  return palabras.every(texto.contains);
}
