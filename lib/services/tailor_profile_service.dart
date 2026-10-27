import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TailorProfileService {
  final SupabaseClient _supabase = Supabase.instance.client;

  /// Seleccionar y subir imagen al Storage de Supabase en el bucket 'talleres_media'
  Future<String?> uploadTrabajoImage(String tallerId) async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );

    if (image == null) return null;

    final file = File(image.path);
    final fileExt = image.path.split('.').last;
    final fileName = '$tallerId/${DateTime.now().millisecondsSinceEpoch}.$fileExt';

    // 1. Subir a Supabase Storage
    await _supabase.storage.from('talleres_media').upload(
          fileName,
          file,
          fileOptions: const FileOptions(cacheControl: '3600', upsert: false),
        );

    // 2. Obtener URL pública
    final String publicUrl =
        _supabase.storage.from('talleres_media').getPublicUrl(fileName);

    // 3. Guardar la URL en la columna 'galeria' de la tabla 'talleres'
    await _supabase.rpc('add_galeria_foto', params: {
      'p_taller_id': tallerId,
      'p_url': publicUrl,
    });

    return publicUrl;
  }
}
