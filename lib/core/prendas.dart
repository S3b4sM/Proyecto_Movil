import 'package:flutter/material.dart';

import 'catalogo_medidas.dart';
import 'medicion_corporal.dart';

/// Una prenda y las medidas que se toman para confeccionarla.
class Prenda {
  final String id;
  final String nombre;
  final IconData icono;

  /// Claves del catálogo de medidas, en el orden en que se toman.
  final List<String> medidas;

  const Prenda(this.id, this.nombre, this.icono, this.medidas);
}

/// Prendas que se pueden elegir antes de medirse, con sus medidas básicas
/// (las que se usan en la vida real para confeccionarlas). El cliente puede
/// quitar o agregar medidas antes de tomarlas.
class CatalogoPrendas {
  CatalogoPrendas._();

  static const List<Prenda> _dama = [
    Prenda('blusa', 'Blusa', Icons.checkroom_rounded, [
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
    ]),
    Prenda('falda', 'Falda', Icons.straighten_rounded, [
      'cintura',
      'altura_cadera',
      'largo_falda',
    ]),
    Prenda('pantalon', 'Pantalón', Icons.accessibility_rounded, [
      'cintura',
      'altura_cadera',
      'cadera',
      'tiro',
      'largo_pantalon',
    ]),
    Prenda('vestido', 'Vestido', Icons.woman_rounded, [
      'espalda',
      'talle_delantero',
      'talle_espalda',
      'busto',
      'separacion_busto',
      'altura_busto',
      'escote',
      'cintura',
      'altura_cadera',
      'cadera',
      'largo_vestido',
    ]),
  ];

  static const List<Prenda> _caballero = [
    Prenda('camisa', 'Camisa', Icons.checkroom_rounded, [
      'cuello',
      'hombros',
      'pecho',
      'cintura',
      'largo_manga',
      'puno',
      'largo_camisa',
    ]),
    Prenda('pantalon', 'Pantalón', Icons.accessibility_rounded, [
      'cintura_pantalon',
      'cadera',
      'tiro',
      'largo_pantalon',
    ]),
    Prenda('saco', 'Saco', Icons.man_rounded, [
      'hombros',
      'espalda',
      'pecho',
      'cintura',
      'largo_manga',
      'largo_saco',
    ]),
    Prenda('chaleco', 'Chaleco', Icons.dry_cleaning_rounded, [
      'pecho',
      'cintura',
      'largo_chaleco',
    ]),
  ];

  /// Prendas de [genero] ('dama' o 'caballero').
  static List<Prenda> de(String genero) =>
      genero == MeasuresCatalog.dama ? _dama : _caballero;

  /// Las medidas de la prenda que existen en el catálogo de [genero].
  static List<String> medidasDe(Prenda prenda, String genero) {
    final validas = MeasuresCatalog.campos(genero).map((m) => m.clave).toSet();
    return [for (final c in prenda.medidas) if (validas.contains(c)) c];
  }

  /// Medidas que se toman con la cámara.
  static List<String> conCamara(Iterable<String> claves) =>
      [for (final c in claves) if (MedidasCamara.puedeMedir(c)) c];

  /// Medidas que se escriben a mano: los largos deseados (blusa, falda,
  /// mangas, escote...) dependen del gusto del cliente, no del cuerpo.
  static List<String> aMano(Iterable<String> claves) =>
      [for (final c in claves) if (!MedidasCamara.puedeMedir(c)) c];
}

/// Lo que eligió el cliente antes de medirse: la prenda (o null si quiere
/// todas las medidas) y las medidas, ya con las que quitó o agregó.
class SeleccionPrenda {
  final Prenda? prenda;
  final List<String> claves;

  const SeleccionPrenda({required this.prenda, required this.claves});

  List<String> get conCamara => CatalogoPrendas.conCamara(claves);
  List<String> get aMano => CatalogoPrendas.aMano(claves);
}
