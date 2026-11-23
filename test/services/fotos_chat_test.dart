import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/core/imagenes.dart';
import 'package:modistapp/services/chat_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final chat = ChatService(client: SupabaseClient('http://localhost', 'test-key'));

  test('las URLs que no son del bucket privado del chat se devuelven igual', () async {
    const catalogo = 'https://x.supabase.co/storage/v1/object/public/catalogo/t1/vestido.jpg';
    expect(await chat.urlFotoVisible(catalogo), catalogo);
  });

  test('ubica la ruta de la foto dentro del bucket del chat', () {
    expect(
      rutaEnBucket(
        'https://x.supabase.co/storage/v1/object/public/chat_fotos/cv1/foto%201.jpg',
        'chat_fotos',
      ),
      'cv1/foto 1.jpg',
    );
    // También desde un enlace ya firmado (al descargar desde el visor)
    expect(
      rutaEnBucket(
        'https://x.supabase.co/storage/v1/object/sign/chat_fotos/cv1/a.jpg?token=abc',
        'chat_fotos',
      ),
      'cv1/a.jpg',
    );
  });
}
