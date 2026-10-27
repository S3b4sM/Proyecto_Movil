import 'package:supabase_flutter/supabase_flutter.dart';

/// Convierte un error de Supabase (o de red) en un mensaje para el usuario.
String mensajeDeError(Object error) {
  if (error is PostgrestException) {
    switch (error.code) {
      case '42501': // RLS o permiso denegado
        return 'No tienes permiso para realizar esta acción.';
      case '23505': // unique_violation
        return 'Ya existe un registro con esos datos.';
      case '23514': // check_violation
        return 'Algún dato no es válido. Revisa los campos.';
      case 'PGRST116': // .single() sin filas
        return 'No se encontró la información solicitada.';
    }
    return error.message;
  }
  if (error is StorageException) {
    if (error.statusCode == '403' || error.statusCode == '401') {
      return 'No tienes permiso para subir archivos a este taller.';
    }
    return 'No se pudo subir el archivo: ${error.message}';
  }
  if (error is AuthException) return error.message;

  final texto = error.toString();
  if (texto.contains('SocketException') ||
      texto.contains('Failed host lookup') ||
      texto.contains('ClientException')) {
    return 'Sin conexión. Revisa tu internet e inténtalo de nuevo.';
  }
  return texto.replaceAll('Exception: ', '');
}
