import 'package:flutter/material.dart';

/// Una medida corporal: clave en `datos_medidas`, nombre visible, cómo
/// tomarla y su unidad (centímetros, salvo la estatura en metros).
class MedidaDef {
  final String clave;
  final String etiqueta;
  final String ayuda;
  final String unidad;

  const MedidaDef(this.clave, this.etiqueta, this.ayuda, {this.unidad = 'cm'});
}

/// Grupo de medidas (parte superior, inferior, general).
class SeccionMedidas {
  final String titulo;
  final IconData icono;
  final List<MedidaDef> medidas;

  const SeccionMedidas(this.titulo, this.icono, this.medidas);
}

/// Catálogo de medidas para confección a medida, en centímetros.
///
/// Las fichas se guardan en la tabla `fichas_medidas`: nombre, genero
/// ('dama' | 'caballero') y `datos` = `{<clave>: '<valor>'}` solo con las
/// medidas que se llenaron (ninguna es obligatoria).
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
  static const _hombro = MedidaDef(
    'largo_hombro',
    'Largo de hombro',
    'Desde la base del cuello hasta la punta del hombro.',
  );
  static const _sisa = MedidaDef(
    'sisa',
    'Sisa',
    'Contorno del brazo pasando por la axila y la punta del hombro.',
  );
  static const _tobillo = MedidaDef(
    'tobillo',
    'Tobillo',
    'Contorno del tobillo, sobre el hueso.',
  );

  static const List<SeccionMedidas> _caballero = [
    SeccionMedidas('Torso y brazos', Icons.accessibility_new, [
      _cuello,
      _hombros,
      _hombro,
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
      _sisa,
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
      MedidaDef(
        'largo_chaleco',
        'Largo de chaleco',
        'Desde la base del cuello, por delante, hasta el largo deseado.',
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
      _tobillo,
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
      _hombro,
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
        'Talle posterior',
        'Desde la base del cuello hasta la cintura, por la espalda.',
      ),
      MedidaDef(
        'espalda',
        'Ancho de espalda',
        'De axila a axila, por la espalda.',
      ),
      MedidaDef(
        'escote',
        'Escote',
        'Profundidad deseada: desde la base del cuello, por delante, hasta donde quieras el escote.',
      ),
      _cintura,
    ]),
    SeccionMedidas('Brazos', Icons.back_hand_outlined, [
      _sisa,
      _manga,
      MedidaDef(
        'largo_manga_corta',
        'Manga corta',
        'Desde la punta del hombro hasta donde quieras la manga corta.',
      ),
      MedidaDef(
        'largo_manga_3_4',
        'Manga 3/4',
        'Desde la punta del hombro hasta un poco abajo del codo, o donde la quieras.',
      ),
      _brazo,
      _puno,
    ]),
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
      _tobillo,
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

  // ---------------------------------------------------------------------
  // Medidas personalizadas: las crea el cliente con el nombre que quiera.
  // Se guardan en `datos` con la clave "personal:<nombre>".
  // ---------------------------------------------------------------------

  static const String prefijoPersonal = 'personal:';

  /// Título de la sección que agrupa las medidas personalizadas.
  static const String tituloPersonales = 'Mis medidas';

  static bool esPersonal(String clave) => clave.startsWith(prefijoPersonal);

  /// Clave de una medida personalizada a partir del nombre que le dio el
  /// cliente (sin espacios de más).
  static String clavePersonal(String nombre) =>
      '$prefijoPersonal${nombre.trim().replaceAll(RegExp(r'\s+'), ' ')}';

  /// Medidas personalizadas que tiene una ficha, en orden alfabético.
  static List<String> personales(Iterable<String> claves) =>
      claves.where(esPersonal).toList()..sort();

  static MedidaDef _personal(String clave) =>
      MedidaDef(clave, clave.substring(prefijoPersonal.length), 'Medida creada por el cliente.');

  /// Definición de una clave: del catálogo o, si es personalizada, con su
  /// nombre.
  static MedidaDef? definicion(String clave) {
    if (esPersonal(clave)) return _personal(clave);
    for (final m in [...campos(dama), ...campos(caballero)]) {
      if (m.clave == clave) return m;
    }
    return null;
  }

  /// Campos del catálogo de [genero] más las medidas personalizadas que
  /// hay en [claves] (al final).
  static List<MedidaDef> camposCon(String genero, Iterable<String> claves) => [
        ...campos(genero),
        for (final c in personales(claves)) _personal(c),
      ];

  /// Secciones del catálogo de [genero] más la sección "Mis medidas" con
  /// las personalizadas que hay en [claves] (si hay alguna).
  static List<SeccionMedidas> seccionesCon(String genero, Iterable<String> claves) {
    final propias = personales(claves);
    return [
      ...secciones(genero),
      if (propias.isNotEmpty)
        SeccionMedidas(tituloPersonales, Icons.edit_note_rounded, [for (final c in propias) _personal(c)]),
    ];
  }

  /// Nombre visible de una clave de medida (de cualquiera de los dos catálogos)
  static String? etiqueta(String clave) {
    if (esPersonal(clave)) return clave.substring(prefijoPersonal.length);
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

  /// Unidad de una clave de medida ('cm' o 'm')
  static String unidad(String clave) {
    for (final m in [...campos(dama), ...campos(caballero)]) {
      if (m.clave == clave) return m.unidad;
    }
    return 'cm';
  }

  /// Valores aceptados de cada medida (en su unidad). Son amplios para
  /// cubrir tallas grandes y pequeñas, pero atrapan errores de digitación
  /// como escribir 900 en lugar de 90 o la estatura en centímetros.
  static const Map<String, (double, double)> _rangos = {
    'estatura': (0.5, 2.5),
    'cuello': (20, 70),
    'hombros': (25, 70),
    'largo_hombro': (6, 25),
    'espalda': (20, 65),
    'pecho': (50, 200),
    'busto': (50, 200),
    'bajo_busto': (45, 180),
    'altura_busto': (10, 45),
    'separacion_busto': (8, 35),
    'talle_delantero': (25, 75),
    'talle_espalda': (25, 70),
    'cintura': (40, 200),
    'abdomen': (45, 210),
    'cintura_pantalon': (40, 200),
    'altura_cadera': (10, 40),
    'cadera': (50, 220),
    'tiro': (15, 50),
    'muslo': (30, 110),
    'rodilla': (25, 70),
    'tobillo': (15, 45),
    'bota': (20, 80),
    'entrepierna': (40, 110),
    'largo_pantalon': (60, 130),
    'sisa': (25, 75),
    'largo_manga': (30, 90),
    'contorno_brazo': (15, 60),
    'puno': (12, 35),
    'largo_camisa': (50, 110),
    'largo_saco': (50, 120),
    'largo_chaleco': (35, 90),
    'escote': (3, 40),
    'largo_manga_corta': (8, 45),
    'largo_manga_3_4': (25, 70),
    'largo_blusa': (35, 100),
    'largo_falda': (25, 130),
    'largo_vestido': (50, 170),
  };

  /// Mínimo y máximo aceptados de una medida.
  static (double, double) rango(String clave) =>
      _rangos[clave] ?? (unidad(clave) == 'm' ? (0.5, 2.5) : (1, 260));

  /// Medidas registradas de una ficha en el orden del catálogo, con su etiqueta
  static Map<String, String> valores(Map<String, dynamic> datos) {
    final resultado = <String, String>{};
    for (final m in camposCon(generoDe(datos), datos.keys)) {
      final v = datos[m.clave]?.toString().trim() ?? '';
      if (v.isNotEmpty) resultado[m.etiqueta] = '$v ${m.unidad}';
    }
    return resultado;
  }
}
