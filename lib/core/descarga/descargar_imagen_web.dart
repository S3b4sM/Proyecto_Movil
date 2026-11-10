import 'dart:js_interop';

import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

import 'nombre_archivo.dart';

/// Guarda la imagen de [url] y devuelve un texto para mostrar al usuario.
Future<String> descargarImagen(String url) async {
  // Se baja primero: el atributo download no sirve con URLs de otro dominio
  final respuesta = await http.get(Uri.parse(url));
  if (respuesta.statusCode != 200) {
    throw Exception('No se pudo bajar la imagen (${respuesta.statusCode}).');
  }
  final blob = web.Blob(
    [respuesta.bodyBytes.toJS].toJS,
    web.BlobPropertyBag(type: respuesta.headers['content-type'] ?? 'image/jpeg'),
  );
  final enlace = web.URL.createObjectURL(blob);
  web.HTMLAnchorElement()
    ..href = enlace
    ..download = nombreArchivo(url)
    ..click();
  web.URL.revokeObjectURL(enlace);
  return 'Imagen descargada';
}
