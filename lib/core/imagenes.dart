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

/// Ruta dentro de [bucket] a partir de su URL pública, o null si la URL
/// no es de ese bucket.
String? rutaEnBucket(String url, String bucket) {
  final marcador = '/$bucket/';
  final i = url.indexOf(marcador);
  if (i < 0) return null;
  return Uri.decodeComponent(url.substring(i + marcador.length).split('?').first);
}
