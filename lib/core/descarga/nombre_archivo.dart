/// Nombre para guardar la imagen de [url]: `modistapp_` más el nombre original.
String nombreArchivo(String url) {
  final segmentos = Uri.tryParse(url)?.pathSegments ?? const [];
  final original = segmentos.isEmpty ? '' : segmentos.last;
  final nombre = original.contains('.') ? original : '${DateTime.now().millisecondsSinceEpoch}.jpg';
  return 'modistapp_$nombre';
}
