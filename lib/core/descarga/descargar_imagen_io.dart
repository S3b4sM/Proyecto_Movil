import 'dart:io';

import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;

import 'nombre_archivo.dart';

/// Guarda la imagen de [url] y devuelve un texto para mostrar al usuario.
Future<String> descargarImagen(String url) async {
  final respuesta = await http.get(Uri.parse(url));
  if (respuesta.statusCode != 200) {
    throw Exception('No se pudo bajar la imagen (${respuesta.statusCode}).');
  }
  final bytes = respuesta.bodyBytes;
  final nombre = nombreArchivo(url);

  if (Platform.isAndroid || Platform.isIOS) {
    if (!await Gal.hasAccess() && !await Gal.requestAccess()) {
      throw Exception('Da permiso para guardar fotos en la galería.');
    }
    await Gal.putImageBytes(bytes, name: nombre.split('.').first);
    return 'Imagen guardada en tu galería';
  }

  // Escritorio: a la carpeta Descargas del usuario
  final casa = Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? '.';
  final archivo = File('$casa${Platform.pathSeparator}Downloads${Platform.pathSeparator}$nombre');
  await archivo.create(recursive: true);
  await archivo.writeAsBytes(bytes);
  return 'Imagen guardada en Descargas';
}
