import 'package:supabase_flutter/supabase_flutter.dart';

/// Convierte un error de Supabase (o de red) en un mensaje para el usuario.
String mensajeDeError(Object error) {
  if (error is PostgrestException) {
    switch (error.code) {
      case '42501': // RLS o permiso denegado
        return 'No tienes permiso para realizar esta acción.';
      case '23505': // unique_violation
        return 'Ya existe un registro con esos datos.';
      case '23503': // foreign_key_violation (p. ej. borrar algo con pedidos)
        return 'No se puede eliminar porque tiene pedidos u otros datos asociados.';
      case '23514': // check_violation
        return 'Algún dato no es válido. Revisa los campos.';
      case 'PGRST205': // tabla inexistente
      case '42703': // columna inexistente
      case 'PGRST202': // función inexistente
        return 'La base de datos no está actualizada. Pide que ejecuten las '
            'migraciones pendientes de supabase/migrations.';
      case 'PGRST116': // .single() sin filas
        return 'No se encontró la información solicitada.';
    }
    return error.message;
  }
  if (error is StorageException) {
    if (error.statusCode == '403' || error.statusCode == '401') {
      return 'No tienes permiso para subir archivos a este taller.';
    }
    if (error.message.toLowerCase().contains('bucket not found')) {
      return 'La base de datos no está actualizada. Pide que ejecuten las '
          'migraciones pendientes de supabase/migrations.';
    }
    return 'No se pudo subir el archivo: ${error.message}';
  }
  if (error is AuthException) {
    final msg = error.message.toLowerCase();
    if (msg.contains('should be different')) {
      return 'La nueva contraseña debe ser distinta de la actual.';
    }
    if (msg.contains('at least') || msg.contains('weak')) {
      return 'La contraseña es muy débil: usa al menos 6 caracteres.';
    }
    if (msg.contains('reauthentication') || msg.contains('session')) {
      return 'Tu sesión expiró. Vuelve a iniciar sesión e inténtalo de nuevo.';
    }
    return error.message;
  }

  final texto = error.toString();
  if (texto.contains('SocketException') ||
      texto.contains('Failed host lookup') ||
      texto.contains('ClientException')) {
    return 'Sin conexión. Revisa tu internet e inténtalo de nuevo.';
  }
  return texto.replaceAll('Exception: ', '');
}
