/// Descarga una imagen por su URL: en Android y iPhone se guarda en la
/// galería; en el navegador se descarga como archivo; en escritorio va a
/// la carpeta Descargas.
library;

export 'descargar_imagen_stub.dart'
    if (dart.library.js_interop) 'descargar_imagen_web.dart'
    if (dart.library.io) 'descargar_imagen_io.dart';
