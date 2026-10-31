import 'catalogo_medidas.dart';

/// Talla orientativa (XS a XXL) según el contorno de busto o pecho,
/// cintura y cadera de una ficha. Sirve de referencia para el cliente; el
/// sastre confecciona con las medidas.
class TallaSugerida {
  final String talla;

  /// Etiquetas de las medidas usadas, por ejemplo ["Busto", "Cintura"].
  final List<String> basadaEn;

  const TallaSugerida(this.talla, this.basadaEn);

  static const _tallas = ['XS', 'S', 'M', 'L', 'XL', 'XXL'];

  // Centro de cada talla en cm (tablas comerciales habituales)
  static const _dama = {
    'busto': [80.0, 86, 92, 98, 104, 110],
    'cintura': [62.0, 68, 74, 80, 86, 92],
    'cadera': [88.0, 94, 100, 106, 112, 118],
  };
  static const _caballero = {
    'pecho': [84.0, 92, 100, 108, 116, 124],
    'cintura': [70.0, 78, 86, 94, 102, 110],
    'cadera': [88.0, 95, 102, 109, 116, 123],
  };

  /// null si la ficha no tiene ninguna de las medidas de referencia.
  static TallaSugerida? calcular(String genero, Map<String, String> datos) {
    final tabla = genero == MeasuresCatalog.dama ? _dama : _caballero;
    final valores = <String, double>{
      for (final clave in tabla.keys)
        clave: ?double.tryParse(datos[clave]?.replaceAll(',', '.') ?? ''),
    };
    if (valores.isEmpty) return null;

    var mejor = 0;
    var menorDiferencia = double.infinity;
    for (var i = 0; i < _tallas.length; i++) {
      var diferencia = 0.0;
      valores.forEach((clave, v) => diferencia += (v - tabla[clave]![i]).abs());
      if (diferencia < menorDiferencia) {
        menorDiferencia = diferencia;
        mejor = i;
      }
    }
    return TallaSugerida(_tallas[mejor], [
      for (final clave in valores.keys) MeasuresCatalog.etiqueta(clave) ?? clave,
    ]);
  }
}
