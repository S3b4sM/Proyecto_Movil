import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/core/imagenes.dart';
import 'package:modistapp/models/conversacion.dart';
import 'package:modistapp/models/pedido.dart';

void main() {
  group('Mensajes', () {
    Map<String, dynamic> fila([Map<String, dynamic> extra = const {}]) => {
          'id': 'm1',
          'conversacion_id': 'c1',
          'autor_id': 'u1',
          'de_taller': false,
          'contenido': 'Hola',
          'created_at': '2026-11-10T15:00:00Z',
          ...extra,
        };

    test('un mensaje viejo (sin columnas nuevas) no está eliminado ni trae medidas', () {
      final m = Mensaje.fromJson(fila());
      expect(m.eliminado, isFalse);
      expect(m.medidasEnviadas, isNull);
    });

    test('lee las medidas enviadas y el estado eliminado', () {
      final m = Mensaje.fromJson(fila({
        'eliminado': true,
        'medidas_enviadas': {
          'ficha_id': 'f1',
          'nombre': 'Mis medidas',
          'genero': 'dama',
          'datos': {'busto': '92', 'cintura': 74},
        },
      }));
      expect(m.eliminado, isTrue);
      expect(m.medidasEnviadas!.nombre, 'Mis medidas');
      expect(m.medidasEnviadas!.datos, {'busto': '92', 'cintura': '74'});
    });

    test('las medidas enviadas se guardan con la forma que espera la base de datos', () {
      const medidas = MedidasEnviadas(nombre: 'Traje', genero: 'caballero', datos: {'pecho': '100'});
      expect(medidas.toJson(), {
        'nombre': 'Traje',
        'genero': 'caballero',
        'datos': {'pecho': '100'},
      });
    });

    test('obtiene la ruta de la foto dentro del bucket', () {
      expect(
        rutaEnBucket('https://x.supabase.co/storage/v1/object/public/chat_fotos/c1/123.jpg', 'chat_fotos'),
        'c1/123.jpg',
      );
      expect(rutaEnBucket('https://otro.com/foto.jpg', 'chat_fotos'), isNull);
    });
  });

  group('Título del encargo', () {
    test('usa la prenda del catálogo si la tiene', () {
      expect(Pedido.tituloEncargo('Vestido de gala', 'Con encaje'), 'Vestido de gala');
    });

    test('en las solicitudes usa la primera frase de la descripción', () {
      expect(
        Pedido.tituloEncargo(null, 'quiero un traje azul para mi boda. Talla 40, entrega en diciembre'),
        'Quiero un traje azul para mi boda',
      );
    });

    test('recorta las descripciones muy largas y tiene un valor por defecto', () {
      final largo = Pedido.tituloEncargo(null, 'a' * 100);
      expect(largo.length, lessThanOrEqualTo(58));
      expect(largo.endsWith('…'), isTrue);
      expect(Pedido.tituloEncargo(null, '   '), 'Pedido personalizado');
    });

    test('muestra la descripción aparte solo si dice más que el título', () {
      Pedido pedido(String? prenda, String? obs) => Pedido(
            id: 'p',
            tallerId: 't',
            clienteId: 'c',
            createdAt: DateTime(2026),
            prendaNombre: prenda,
            observaciones: obs,
          );
      expect(pedido(null, 'Arreglo de basta').tieneDetalleEncargo, isFalse);
      expect(pedido(null, 'Arreglo de basta. Dos pantalones').tieneDetalleEncargo, isTrue);
      expect(pedido('Camisa', 'Manga larga').tieneDetalleEncargo, isTrue);
    });
  });
}
