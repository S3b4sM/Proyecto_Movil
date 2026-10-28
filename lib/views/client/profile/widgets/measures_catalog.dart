import 'package:flutter/material.dart';

/// Una medida corporal: clave en `medidas_perfil.datos`, nombre visible,
/// cómo tomarla y su unidad (centímetros, salvo la estatura en metros).
class MedidaDef {
  final String clave;
  final String etiqueta;
  final String ayuda;
  final String unidad;

  const MedidaDef(this.clave, this.etiqueta, this.ayuda, {this.unidad = 'cm'});

  bool get enMetros => unidad == 'm';

  /// Rango aceptado al escribir la medida
  double get minimo => enMetros ? 0.5 : 1;
  double get maximo => enMetros ? 2.5 : 250;
}

/// Grupo de medidas (parte superior, inferior, general).
class SeccionMedidas {
  final String titulo;
  final IconData icono;
  final List<MedidaDef> medidas;

  const SeccionMedidas(this.titulo, this.icono, this.medidas);
}

/// Catálogo de medidas para confección a medida.
///
/// Las fichas se guardan en la tabla `medidas_perfil` con las columnas
/// `nombre`, `genero` ('dama'|'caballero'), `notas` y `datos`
/// (`{<clave>: '<valor>'}`). Todo en centímetros, salvo la estatura en metros.
class MeasuresCatalog {
  MeasuresCatalog._();

  static const String dama = 'dama';
  static const String caballero = 'caballero';

  // Medidas comunes a ambos catálogos
  static const _estatura = MedidaDef(
    'estatura',
    'Estatura',
    'De pie, descalzo, desde la coronilla hasta el suelo. En metros, por ejemplo 1.65.',
    unidad: 'm',
  );
  static const _cuello = MedidaDef(
    'cuello',
    'Cuello',
    'Contorno de la base del cuello, dejando un dedo de holgura.',
  );
  static const _hombros = MedidaDef(
    'hombros',
    'Ancho de hombros',
    'De la punta de un hombro a la otra, por la espalda.',
  );
  static const _cintura = MedidaDef(
    'cintura',
    'Cintura',
    'Contorno en la parte más estrecha del torso.',
  );
  static const _cadera = MedidaDef(
    'cadera',
    'Cadera',
    'Contorno en la parte más ancha de los glúteos.',
  );
  static const _manga = MedidaDef(
    'largo_manga',
    'Largo de manga',
    'Desde la punta del hombro hasta la muñeca, con el brazo relajado.',
  );
  static const _brazo = MedidaDef(
    'contorno_brazo',
    'Contorno de brazo',
    'Contorno en la parte más ancha del brazo (bíceps).',
  );
  static const _puno = MedidaDef(
    'puno',
    'Puño / muñeca',
    'Contorno de la muñeca, sobre el hueso.',
  );
  static const _tiro = MedidaDef(
    'tiro',
    'Tiro',
    'Sentado: desde la cintura hasta el asiento, por el costado.',
  );
  static const _muslo = MedidaDef(
    'muslo',
    'Muslo',
    'Contorno en la parte más ancha del muslo.',
  );
  static const _rodilla = MedidaDef(
    'rodilla',
    'Rodilla',
    'Contorno de la rodilla, ligeramente flexionada.',
  );
  static const _entrepierna = MedidaDef(
    'entrepierna',
    'Entrepierna',
    'Desde la entrepierna hasta el tobillo, por dentro.',
  );
  static const _largoPantalon = MedidaDef(
    'largo_pantalon',
    'Largo de pantalón',
    'Desde la cintura hasta el suelo, por el costado.',
  );

  static const List<SeccionMedidas> _caballero = [
    SeccionMedidas('Torso y brazos', Icons.accessibility_new, [
      _cuello,
      _hombros,
      MedidaDef(
        'pecho',
        'Pecho',
        'Contorno en la parte más ancha del pecho, bajo las axilas.',
      ),
      MedidaDef(
        'espalda',
        'Ancho de espalda',
        'De axila a axila, por la espalda.',
      ),
      _cintura,
      MedidaDef('abdomen', 'Abdomen', 'Contorno a la altura del ombligo.'),
      _manga,
      _brazo,
      _puno,
      MedidaDef(
        'largo_camisa',
        'Largo de camisa',
        'Desde la base del cuello hasta donde quieras el ruedo.',
      ),
      MedidaDef(
        'largo_saco',
        'Largo de saco',
        'Desde la base del cuello, por la espalda, hasta el largo deseado.',
      ),
    ]),
    SeccionMedidas('Pantalón', Icons.straighten, [
      MedidaDef(
        'cintura_pantalon',
        'Cintura de pantalón',
        'Contorno donde usualmente llevas el pantalón.',
      ),
      _cadera,
      _tiro,
      _muslo,
      _rodilla,
      MedidaDef(
        'bota',
        'Ancho de bota',
        'Contorno deseado del ruedo del pantalón.',
      ),
      _entrepierna,
      _largoPantalon,
    ]),
    SeccionMedidas('General', Icons.height, [_estatura]),
  ];

  static const List<SeccionMedidas> _dama = [
    SeccionMedidas('Busto y torso', Icons.accessibility_new, [
      _cuello,
      _hombros,
      MedidaDef(
        'busto',
        'Busto',
        'Contorno en la parte más prominente del busto.',
      ),
      MedidaDef('bajo_busto', 'Bajo busto', 'Contorno justo debajo del busto.'),
      MedidaDef(
        'altura_busto',
        'Altura de busto',
        'Desde el hombro hasta el pezón.',
      ),
      MedidaDef(
        'separacion_busto',
        'Separación de busto',
        'Distancia entre pezón y pezón.',
      ),
      MedidaDef(
        'talle_delantero',
        'Talle delantero',
        'Desde el hombro, pasando por el busto, hasta la cintura.',
      ),
      MedidaDef(
        'talle_espalda',
        'Talle de espalda',
        'Desde la base del cuello hasta la cintura, por la espalda.',
      ),
      MedidaDef(
        'espalda',
        'Ancho de espalda',
        'De axila a axila, por la espalda.',
      ),
      _cintura,
    ]),
    SeccionMedidas('Brazos', Icons.back_hand_outlined, [_manga, _brazo, _puno]),
    SeccionMedidas('Cadera y piernas', Icons.straighten, [
      _cadera,
      MedidaDef(
        'altura_cadera',
        'Altura de cadera',
        'Desde la cintura hasta la parte más ancha de la cadera.',
      ),
      _tiro,
      _muslo,
      _rodilla,
      _entrepierna,
      _largoPantalon,
    ]),
    SeccionMedidas('Largos de prenda', Icons.checkroom_outlined, [
      MedidaDef(
        'largo_blusa',
        'Largo de blusa',
        'Desde el hombro hasta el largo deseado.',
      ),
      MedidaDef(
        'largo_falda',
        'Largo de falda',
        'Desde la cintura hasta el largo deseado.',
      ),
      MedidaDef(
        'largo_vestido',
        'Largo de vestido',
        'Desde el hombro hasta el largo deseado.',
      ),
    ]),
    SeccionMedidas('General', Icons.height, [_estatura]),
  ];

  static List<SeccionMedidas> secciones(String genero) =>
      genero == dama ? _dama : _caballero;

  static List<MedidaDef> campos(String genero) =>
      secciones(genero).expand((s) => s.medidas).toList();

  /// Nombre visible de una clave de medida (de cualquiera de los dos catálogos)
  static String? etiqueta(String clave) {
    for (final m in [...campos(dama), ...campos(caballero)]) {
      if (m.clave == clave) return m.etiqueta;
    }
    return null;
  }

  /// Género de una ficha guardada. Las fichas antiguas sin género se consideran de caballero
  /// (usaban la clave "pecho"), salvo que tengan medidas exclusivas de dama.
  static String generoDe(Map<String, dynamic> datos) {
    final g = datos['genero']?.toString();
    if (g == dama || g == caballero) return g!;
    return datos.containsKey('busto') ? dama : caballero;
  }

  /// Valor de una medida como texto, corrigiendo estaturas antiguas en cm (ej. 165 -> 1.65)
  static String normalizar(MedidaDef m, dynamic valor) {
    final t = valor?.toString().trim().replaceAll(',', '.') ?? '';
    if (t.isEmpty || !m.enMetros) return t;
    final n = double.tryParse(t);
    if (n != null && n > 3) {
      return (n / 100).toStringAsFixed(2);
    }
    return t;
  }

  /// Une una fila de `medidas_perfil` en un solo mapa:
  /// las medidas de `datos` más `nombre_ficha`, `genero` y `notas`.
  static Map<String, dynamic> datosDeFila(Map<String, dynamic> fila) {
    final raw = fila['datos'];
    return {
      if (raw is Map) ...Map<String, dynamic>.from(raw),
      'nombre_ficha': fila['nombre'],
      'genero': fila['genero'],
      'notas': fila['notas'],
    };
  }

  /// Medidas registradas de una ficha en el orden del catálogo, con su etiqueta
  static Map<String, String> valores(Map<String, dynamic> datos) {
    final resultado = <String, String>{};
    for (final m in campos(generoDe(datos))) {
      final v = normalizar(m, datos[m.clave]);
      if (v.isNotEmpty) resultado[m.etiqueta] = '$v ${m.unidad}';
    }
    return resultado;
  }
}
