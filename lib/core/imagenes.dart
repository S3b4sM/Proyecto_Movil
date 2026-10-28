/// Content-Type de una imagen según su extensión (jpg por defecto).
String tipoImagen(String ext) {
  switch (ext.toLowerCase().replaceAll('.', '')) {
    case 'png':
      return 'image/png';
    case 'webp':
      return 'image/webp';
    case 'gif':
      return 'image/gif';
    case 'heic':
      return 'image/heic';
    default:
      return 'image/jpeg';
  }
}

/// Extensión de un nombre de archivo ("foto.PNG" -> "PNG"), o "jpg".
String extensionDe(String nombre) {
  final punto = nombre.lastIndexOf('.');
  return punto == -1 ? 'jpg' : nombre.substring(punto + 1);
}
