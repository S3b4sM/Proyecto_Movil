import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/core/catalogo_medidas.dart';
import 'package:modistapp/core/prendas.dart';

Prenda _prenda(String genero, String id) =>
    CatalogoPrendas.de(genero).firstWhere((p) => p.id == id);

void main() {
  const dama = MeasuresCatalog.dama;
  const caballero = MeasuresCatalog.caballero;

  test('blusa: las medidas básicas que se toman en la vida real', () {
    expect(CatalogoPrendas.medidasDe(_prenda(dama, 'blusa'), dama), [
      'espalda',
      'talle_delantero',
      'talle_espalda',
      'busto',
      'separacion_busto',
      'altura_busto',
      'escote',
      'cintura',
      'largo_blusa',
      'largo_manga_corta',
      'largo_manga',
      'largo_manga_3_4',
      'puno',
    ]);
  });

  test('falda y pantalón de dama', () {
    expect(CatalogoPrendas.medidasDe(_prenda(dama, 'falda'), dama),
        ['cintura', 'altura_cadera', 'largo_falda']);
    expect(CatalogoPrendas.medidasDe(_prenda(dama, 'pantalon'), dama),
        ['cintura', 'altura_cadera', 'cadera', 'tiro', 'largo_pantalon']);
  });

  test('todas las medidas de cada prenda existen en el catálogo de su género', () {
    for (final genero in [dama, caballero]) {
      final claves = MeasuresCatalog.campos(genero).map((m) => m.clave).toSet();
      for (final p in CatalogoPrendas.de(genero)) {
        for (final c in p.medidas) {
          expect(claves, contains(c), reason: '${p.nombre} ($genero): $c');
        }
      }
    }
  });

  test('los largos a gusto del cliente van a mano; el cuerpo, con la cámara', () {
    final blusa = SeleccionPrenda(
      prenda: _prenda(dama, 'blusa'),
      claves: CatalogoPrendas.medidasDe(_prenda(dama, 'blusa'), dama),
    );
    expect(blusa.aMano, ['escote', 'largo_blusa', 'largo_manga_corta', 'largo_manga_3_4']);
    expect(blusa.conCamara, containsAll(['busto', 'cintura', 'largo_manga', 'puno']));
    expect(blusa.conCamara.length + blusa.aMano.length, blusa.claves.length);

    final falda = SeleccionPrenda(prenda: null, claves: const ['cintura', 'altura_cadera', 'largo_falda']);
    expect(falda.conCamara, ['cintura', 'altura_cadera']);
    expect(falda.aMano, ['largo_falda']);
  });

  test('las medidas nuevas tienen nombre y rango propios', () {
    expect(MeasuresCatalog.etiqueta('escote'), 'Escote');
    expect(MeasuresCatalog.etiqueta('largo_manga_corta'), 'Manga corta');
    expect(MeasuresCatalog.etiqueta('largo_manga_3_4'), 'Manga 3/4');
    expect(MeasuresCatalog.etiqueta('talle_espalda'), 'Talle posterior');
    expect(MeasuresCatalog.rango('largo_manga_3_4'), (25, 70));
  });
}
