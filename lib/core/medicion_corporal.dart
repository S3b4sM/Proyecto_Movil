import 'dart:math' as math;
import 'catalogo_medidas.dart';

// Medición del cuerpo con la cámara (sin dependencias de ML Kit, para
// poder probarla). La cámara entrega los puntos del cuerpo (hombros,
// codos, caderas...) en píxeles y, opcionalmente, una máscara con la
// silueta. Con la estatura de la persona se pasan los píxeles a cm:
// * Largos (manga, entrepierna, largo de pantalón...): distancias entre
//   puntos, con la foto de frente.
// * Contornos (busto, cintura, cadera...): ancho de la silueta de frente
//   y fondo de la silueta de lado, aproximados como una elipse.
// Son medidas sugeridas: la persona o el sastre las confirma o ajusta.

/// Puntos del cuerpo que se usan (subconjunto de los 33 de MediaPipe).
enum Punto {
  nariz,
  ojoIzq,
  ojoDer,
  hombroIzq,
  hombroDer,
  codoIzq,
  codoDer,
  munecaIzq,
  munecaDer,
  caderaIzq,
  caderaDer,
  rodillaIzq,
  rodillaDer,
  tobilloIzq,
  tobilloDer,
  talonIzq,
  talonDer,
  pieIzq,
  pieDer,
}

class PuntoPose {
  final double x;
  final double y;

  /// Probabilidad de que el punto esté bien ubicado (0 a 1).
  final double confianza;

  const PuntoPose(this.x, this.y, [this.confianza = 1]);

  double distancia(PuntoPose o) => math.sqrt(math.pow(x - o.x, 2) + math.pow(y - o.y, 2));
}

/// Puntos del cuerpo en una imagen de [ancho] x [alto] píxeles (ya
/// enderezada: la persona de pie se ve vertical).
class PoseCuerpo {
  final Map<Punto, PuntoPose> puntos;
  final double ancho;
  final double alto;

  const PoseCuerpo(this.puntos, {required this.ancho, required this.alto});

  static const confianzaMinima = 0.5;

  /// El punto, si se detectó con suficiente confianza.
  PuntoPose? operator [](Punto p) {
    final punto = puntos[p];
    return punto != null && punto.confianza >= confianzaMinima ? punto : null;
  }

  /// Punto medio entre dos puntos (o el que exista).
  PuntoPose? medio(Punto a, Punto b) {
    final pa = this[a], pb = this[b];
    if (pa == null) return pb;
    if (pb == null) return pa;
    return PuntoPose((pa.x + pb.x) / 2, (pa.y + pb.y) / 2);
  }

  /// Altura del suelo: lo más bajo de talones, pies o tobillos.
  double? get pisoY {
    final ys = [
      for (final p in [Punto.talonIzq, Punto.talonDer, Punto.pieIzq, Punto.pieDer]) ?this[p]?.y,
    ];
    if (ys.isNotEmpty) return ys.reduce(math.max);
    final tobillo = medio(Punto.tobilloIzq, Punto.tobilloDer);
    // El tobillo está a ~4 % de la estatura del suelo
    if (tobillo == null) return null;
    final ojos = ojosY;
    return ojos == null ? null : tobillo.y + (tobillo.y - ojos) * 0.042;
  }

  double? get ojosY => medio(Punto.ojoIzq, Punto.ojoDer)?.y ?? this[Punto.nariz]?.y;

  /// Estatura en píxeles. Los ojos están al 93,6 % de la estatura
  /// (proporciones de Drillis y Contini).
  double? get estaturaPx {
    final piso = pisoY, ojos = ojosY;
    if (piso == null || ojos == null || piso <= ojos) return null;
    return (piso - ojos) / 0.936;
  }

  /// Promedio robusto (mediana) de varias tomas de la misma postura.
  static PoseCuerpo mediana(List<PoseCuerpo> poses) {
    assert(poses.isNotEmpty);
    final puntos = <Punto, PuntoPose>{};
    for (final p in Punto.values) {
      final lista = [for (final pose in poses) ?pose[p]];
      if (lista.length * 2 < poses.length) continue;
      puntos[p] = PuntoPose(
        _mediana([for (final x in lista) x.x]),
        _mediana([for (final x in lista) x.y]),
        _mediana([for (final x in lista) x.confianza]),
      );
    }
    return PoseCuerpo(puntos, ancho: poses.first.ancho, alto: poses.first.alto);
  }
}

/// Silueta de la persona: confianza (0 a 1) de que cada píxel sea cuerpo.
/// Puede tener otra resolución que la imagen de la pose.
class MascaraCuerpo {
  final int ancho;
  final int alto;
  final List<double> valores;

  const MascaraCuerpo(this.ancho, this.alto, this.valores);

  bool esCuerpo(int x, int y) =>
      x >= 0 && y >= 0 && x < ancho && y < alto && valores[y * ancho + x] >= 0.5;
}

enum Confianza { alta, media, baja }

class MedidaEstimada {
  final String clave;

  /// En cm (redondeada a medio centímetro).
  final double valor;
  final Confianza confianza;

  const MedidaEstimada(this.clave, this.valor, this.confianza);

  /// "38.5" o "40"
  String get texto => valor == valor.roundToDouble() ? valor.toInt().toString() : valor.toStringAsFixed(1);

  @override
  String toString() => '$clave: $texto cm ($confianza)';
}

/// Qué se puede medir con la cámara.
class MedidasCamara {
  MedidasCamara._();

  /// Con la foto de frente.
  static const largos = {
    'hombros',
    'largo_hombro',
    'espalda',
    'largo_manga',
    'talle_espalda',
    'talle_delantero',
    'altura_busto',
    'separacion_busto',
    'altura_cadera',
    'tiro',
    'entrepierna',
    'largo_pantalon',
  };

  /// Necesitan también la foto de lado.
  static const contornos = {
    'cuello',
    'busto',
    'pecho',
    'bajo_busto',
    'cintura',
    'abdomen',
    'cintura_pantalon',
    'cadera',
    'muslo',
    'rodilla',
    'tobillo',
    'contorno_brazo',
    'puno',
  };

  static bool puedeMedir(String clave) => largos.contains(clave) || contornos.contains(clave);

  static bool necesitaLado(Iterable<String> claves) => claves.any(contornos.contains);

  /// Medidas del catálogo de [genero] que salen con la cámara.
  static List<String> delCatalogo(String genero) => [
        for (final m in MeasuresCatalog.campos(genero))
          if (puedeMedir(m.clave)) m.clave,
      ];
}

/// Lo que se midió en una toma (una foto de frente o de lado), en cm.
class AnalisisToma {
  /// Largos medidos (solo en la toma de frente).
  final Map<String, double> largos;

  /// De frente: ancho de la silueta a la altura de cada contorno.
  /// De lado: fondo (grosor) de la silueta.
  final Map<String, double> anchos;

  /// Contornos donde el brazo tocaba el torso (el ancho puede salir de más).
  final Set<String> dudosos;

  /// Altura de cada contorno como fracción de la estatura, medida desde
  /// el suelo, para buscar la misma altura en la toma de lado.
  final Map<String, double> alturas;

  /// La silueta mostró la entrepierna (separación entre las piernas).
  final bool entrepiernaVisible;

  const AnalisisToma({
    this.largos = const {},
    this.anchos = const {},
    this.dudosos = const {},
    this.alturas = const {},
    this.entrepiernaVisible = false,
  });
}

/// Indicaciones para ubicarse frente a la cámara.
enum Indicacion {
  sinPersona('Ubícate frente a la cámara, de cuerpo completo'),
  alejate('Aléjate un poco: necesito verte de pies a cabeza'),
  acercate('Acércate un poco a la cámara'),
  centrate('Muévete al centro de la imagen'),
  ponteDeFrente('Ponte de frente a la cámara'),
  abreBrazos('Separa un poco los brazos del cuerpo'),
  separaPies('Separa un poco los pies'),
  giraDeLado('Gira de lado, como de perfil'),
  faltaLuz('Necesito más luz: busca un lugar bien iluminado'),
  quieto('¡Así! Quédate quieto'),
  listo('Listo');

  final String texto;
  const Indicacion(this.texto);
}

class Medicion {
  Medicion._();

  /// Revisa si la persona está bien ubicada para la toma de frente o de
  /// lado ([lado]).
  static Indicacion revisarEncuadre(PoseCuerpo? pose, {required bool lado}) {
    if (pose == null) return Indicacion.sinPersona;
    final hombros = [pose[Punto.hombroIzq], pose[Punto.hombroDer]].nonNulls.toList();
    final caderas = [pose[Punto.caderaIzq], pose[Punto.caderaDer]].nonNulls.toList();
    if (hombros.isEmpty || caderas.isEmpty || pose.ojosY == null) {
      return Indicacion.sinPersona;
    }
    final piso = pose.pisoY;
    final pies = [Punto.tobilloIzq, Punto.tobilloDer].any((p) => pose[p] != null);
    final cabeza = pose.ojosY!;
    if (!pies || piso == null || piso > pose.alto * 0.985 || cabeza < pose.alto * 0.04) {
      return Indicacion.alejate;
    }
    final estatura = pose.estaturaPx;
    if (estatura == null) return Indicacion.sinPersona;
    if (estatura < pose.alto * 0.5) return Indicacion.acercate;

    final centro = pose.medio(Punto.caderaIzq, Punto.caderaDer)!.x;
    if (centro < pose.ancho * 0.25 || centro > pose.ancho * 0.75) {
      return Indicacion.centrate;
    }

    final anchoHombros = hombros.length == 2 ? (hombros[0].x - hombros[1].x).abs() : 0.0;
    if (lado) {
      return anchoHombros > estatura * 0.09 ? Indicacion.giraDeLado : Indicacion.listo;
    }
    if (hombros.length < 2 || anchoHombros < estatura * 0.14) {
      return Indicacion.ponteDeFrente;
    }
    // Brazos separados del torso para ver la silueta de la cintura
    for (final (muneca, cadera) in [
      (Punto.munecaIzq, Punto.caderaIzq),
      (Punto.munecaDer, Punto.caderaDer),
    ]) {
      final m = pose[muneca], c = pose[cadera];
      if (m != null && c != null && (m.x - c.x).abs() < estatura * 0.07) {
        return Indicacion.abreBrazos;
      }
    }
    final ti = pose[Punto.tobilloIzq], td = pose[Punto.tobilloDer];
    if (ti != null && td != null && (ti.x - td.x).abs() < estatura * 0.06) {
      return Indicacion.separaPies;
    }
    return Indicacion.listo;
  }

  /// true si la persona casi no se movió entre dos tomas.
  static bool estaQuieto(PoseCuerpo a, PoseCuerpo b) {
    final escala = a.estaturaPx ?? a.alto;
    var maximo = 0.0;
    for (final p in [Punto.nariz, Punto.hombroIzq, Punto.hombroDer, Punto.caderaIzq, Punto.caderaDer]) {
      final pa = a[p], pb = b[p];
      if (pa == null || pb == null) continue;
      maximo = math.max(maximo, pa.distancia(pb));
    }
    return maximo < escala * 0.015;
  }

  /// Mide una toma. [alturasFrente] son las alturas de los contornos que
  /// se encontraron de frente (para la toma de lado).
  static AnalisisToma? analizar(
    PoseCuerpo pose,
    MascaraCuerpo? mascara, {
    required double estaturaCm,
    required bool lado,
    Map<String, double> alturasFrente = const {},
  }) {
    final estaturaPx = pose.estaturaPx;
    final piso = pose.pisoY;
    final hombro = pose.medio(Punto.hombroIzq, Punto.hombroDer);
    final cadera = pose.medio(Punto.caderaIzq, Punto.caderaDer);
    if (estaturaPx == null || piso == null || hombro == null || cadera == null) return null;

    final silueta = mascara == null ? null : _Silueta(mascara, pose);
    // Con la silueta, la estatura se mide hasta la coronilla
    var altoPx = estaturaPx;
    final coronilla = silueta?.coronilla(pose[Punto.nariz] ?? hombro, estaturaPx);
    if (coronilla != null) {
      final conSilueta = piso - coronilla;
      if ((conSilueta - estaturaPx).abs() < estaturaPx * 0.08) altoPx = conSilueta;
    }
    final cm = estaturaCm / altoPx;
    final torso = cadera.y - hombro.y;
    if (torso <= 0) return null;

    double alturaDe(double y) => (piso - y) / altoPx;
    double yDe(double altura) => piso - altura * altoPx;

    // Alturas del cuerpo (ver proporciones de Drillis y Contini)
    final nariz = pose[Punto.nariz];
    final cinturaY = cadera.y - 0.35 * torso;
    final filas = <String, double>{
      'cuello': nariz == null ? hombro.y - 0.03 * altoPx : hombro.y - 0.35 * (hombro.y - nariz.y),
      'busto': hombro.y + 0.33 * torso,
      'bajo_busto': hombro.y + 0.45 * torso,
      'cintura': cinturaY,
      'abdomen': cadera.y - 0.24 * torso,
      'cintura_pantalon': cadera.y - 0.15 * torso,
      'cadera': cadera.y + 0.08 * torso,
    };
    final rodilla = pose.medio(Punto.rodillaIzq, Punto.rodillaDer);
    final tobillo = pose.medio(Punto.tobilloIzq, Punto.tobilloDer);

    if (lado) {
      // Mismas alturas que de frente; el fondo de la silueta en cada una
      final anchos = <String, double>{};
      if (silueta != null) {
        for (final MapEntry(key: clave, value: altura) in alturasFrente.entries) {
          if (clave == 'contorno_brazo' || clave == 'puno') continue;
          final y = yDe(altura);
          final centro = _ejeCuerpo(pose, y);
          final ancho = silueta.ancho(centro, y, 1, 0, maximo: altoPx * 0.45);
          if (ancho != null) anchos[clave] = ancho * cm;
        }
      }
      return AnalisisToma(anchos: anchos);
    }

    // Entrepierna: con la silueta, donde las piernas se separan
    double entrepiernaY = cadera.y + 0.24 * torso;
    var entrepiernaVisible = false;
    if (silueta != null && rodilla != null) {
      final y = silueta.entrepierna(cadera.x, desde: rodilla.y, hasta: cadera.y);
      if (y != null) {
        entrepiernaY = y;
        entrepiernaVisible = true;
      }
    }
    filas['cadera'] = silueta?.filaMasAncha(cadera.x, cinturaY, entrepiernaY) ?? filas['cadera']!;
    filas['muslo'] = entrepiernaY + 0.03 * altoPx;
    if (rodilla != null) filas['rodilla'] = rodilla.y;
    if (tobillo != null) filas['tobillo'] = tobillo.y - 0.012 * altoPx;

    final largos = <String, double>{};
    final hi = pose[Punto.hombroIzq], hd = pose[Punto.hombroDer];
    final anchoHombrosPx = hi != null && hd != null ? hi.distancia(hd) : null;
    if (anchoHombrosPx != null) {
      final hombros = anchoHombrosPx * cm * 1.08;
      largos['hombros'] = hombros;
      largos['espalda'] = hombros * 0.86;
      largos['separacion_busto'] = hombros * 0.45;
    }

    // Manga: hombro -> codo -> muñeca, promedio de los brazos visibles
    final mangas = <double>[];
    for (final (h, c, m) in [
      (Punto.hombroIzq, Punto.codoIzq, Punto.munecaIzq),
      (Punto.hombroDer, Punto.codoDer, Punto.munecaDer),
    ]) {
      final ph = pose[h], pc = pose[c], pm = pose[m];
      if (ph != null && pc != null && pm != null) {
        mangas.add((ph.distancia(pc) + pc.distancia(pm)) * cm + 1.5);
      }
    }
    if (mangas.isNotEmpty) largos['largo_manga'] = mangas.reduce((a, b) => a + b) / mangas.length;

    final baseCuello = hombro.y - 0.02 * altoPx;
    largos['talle_espalda'] = (cinturaY - baseCuello) * cm * 1.04;
    largos['talle_delantero'] = (cinturaY - baseCuello) * cm * 1.2;
    largos['altura_busto'] = (filas['busto']! - baseCuello) * cm * 1.25;
    largos['altura_cadera'] = (filas['cadera']! - cinturaY) * cm;
    largos['largo_pantalon'] = (piso - cinturaY) * cm;
    largos['tiro'] = (entrepiernaY - cinturaY) * cm + 2;
    if (tobillo != null) largos['entrepierna'] = (tobillo.y - entrepiernaY) * cm;

    // Anchos de la silueta
    final anchos = <String, double>{};
    final dudosos = <String>{};
    if (silueta != null) {
      for (final clave in ['cuello', 'busto', 'bajo_busto', 'cintura', 'abdomen', 'cintura_pantalon', 'cadera']) {
        final y = filas[clave]!;
        final (izq, der) = _limitesBrazos(pose, y, altoPx);
        final medida = silueta.anchoLimitado(cadera.x, y, izq, der);
        if (medida == null) continue;
        anchos[clave] = medida.$1 * cm;
        if (medida.$2) dudosos.add(clave);
      }
      if (largos.containsKey('hombros') && anchos.containsKey('cuello')) {
        largos['largo_hombro'] = (largos['hombros']! - anchos['cuello']!) / 2;
      }
      // Piernas: una pierna a la vez, promedio de las dos
      for (final clave in ['muslo', 'rodilla', 'tobillo']) {
        final y = filas[clave];
        if (y == null) continue;
        final medidas = <double>[];
        for (final (c, r) in [(Punto.caderaIzq, Punto.rodillaIzq), (Punto.caderaDer, Punto.rodillaDer)]) {
          final pc = pose[c], pr = pose[r];
          if (pc == null || pr == null) continue;
          final x = _xEnLinea(pc, pr, y);
          final a = silueta.ancho(x, y, 1, 0, maximo: altoPx * 0.15);
          if (a != null) medidas.add(a);
        }
        if (medidas.isNotEmpty) anchos[clave] = medidas.reduce(math.min) * cm;
      }
      // Brazo y muñeca: ancho perpendicular al brazo
      for (final (clave, desde, hasta, t) in [
        ('contorno_brazo', Punto.hombroIzq, Punto.codoIzq, 0.4),
        ('contorno_brazo', Punto.hombroDer, Punto.codoDer, 0.4),
        ('puno', Punto.codoIzq, Punto.munecaIzq, 0.92),
        ('puno', Punto.codoDer, Punto.munecaDer, 0.92),
      ]) {
        final a = pose[desde], b = pose[hasta];
        if (a == null || b == null || anchos.containsKey(clave)) continue;
        final largo = a.distancia(b);
        if (largo == 0) continue;
        final x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t;
        final ancho = silueta.ancho(x, y, -(b.y - a.y) / largo, (b.x - a.x) / largo, maximo: altoPx * 0.08);
        if (ancho != null) anchos[clave] = ancho * cm;
      }
    } else if (anchoHombrosPx != null) {
      largos['largo_hombro'] = largos['hombros']! * 0.31;
    }

    final alturas = {
      for (final MapEntry(key: clave, value: y) in filas.entries)
        if (anchos.containsKey(clave)) clave: alturaDe(y),
    };
    return AnalisisToma(
      largos: largos,
      anchos: anchos,
      dudosos: dudosos,
      alturas: alturas,
      entrepiernaVisible: entrepiernaVisible,
    );
  }

  /// Junta varias tomas de frente y de lado (mediana de cada medida) y
  /// calcula las medidas del catálogo de [genero].
  static Map<String, MedidaEstimada> combinar({
    required String genero,
    required List<AnalisisToma> frente,
    List<AnalisisToma> lado = const [],
  }) {
    final claves = MeasuresCatalog.campos(genero).map((m) => m.clave).toSet();
    final resultado = <String, MedidaEstimada>{};
    void agregar(String clave, double? valor, Confianza confianza) {
      if (valor == null || !claves.contains(clave) || !valor.isFinite || valor <= 0) return;
      resultado[clave] = MedidaEstimada(clave, (valor * 2).round() / 2, confianza);
    }

    double? mediana(Iterable<AnalisisToma> tomas, Map<String, double> Function(AnalisisToma) de, String clave) {
      final valores = [for (final t in tomas) ?de(t)[clave]];
      return valores.length * 2 < tomas.length || valores.isEmpty ? null : _mediana(valores);
    }

    final conEntrepierna = frente.where((t) => t.entrepiernaVisible).length * 2 >= frente.length;
    for (final clave in MedidasCamara.largos) {
      agregar(clave, mediana(frente, (t) => t.largos, clave), switch (clave) {
        'largo_manga' || 'largo_pantalon' => Confianza.alta,
        'hombros' || 'talle_espalda' || 'tiro' || 'altura_cadera' => Confianza.media,
        'entrepierna' => conEntrepierna ? Confianza.alta : Confianza.media,
        _ => Confianza.baja,
      });
    }

    // Contornos: elipse con el ancho (frente) y el fondo (lado)
    for (final clave in MedidasCamara.contornos) {
      final fila = clave == 'pecho' ? 'busto' : clave;
      final ancho = mediana(frente, (t) => t.anchos, fila);
      if (ancho == null) continue;
      final dudoso = frente.where((t) => t.dudosos.contains(fila)).length * 2 > frente.length;
      if (fila == 'contorno_brazo' || fila == 'puno') {
        // Brazo y muñeca: casi redondos
        agregar(clave, math.pi * ancho * 0.95, Confianza.baja);
        continue;
      }
      final fondo = mediana(lado, (t) => t.anchos, fila);
      if (fondo == null) continue;
      final torso = !{'muslo', 'rodilla', 'tobillo'}.contains(fila);
      agregar(
        clave,
        perimetroElipse(ancho / 2, fondo / 2),
        torso && !dudoso ? Confianza.media : Confianza.baja,
      );
    }
    return resultado;
  }

  /// Perímetro de una elipse (aproximación de Ramanujan).
  static double perimetroElipse(double a, double b) {
    final h = math.pow(a - b, 2) / math.pow(a + b, 2);
    return math.pi * (a + b) * (1 + 3 * h / (10 + math.sqrt(4 - 3 * h)));
  }

  /// Centro del cuerpo a la altura [y] (en la toma de lado).
  static double _ejeCuerpo(PoseCuerpo pose, double y) {
    final h = pose.medio(Punto.hombroIzq, Punto.hombroDer)!;
    final c = pose.medio(Punto.caderaIzq, Punto.caderaDer)!;
    if (y <= c.y) return _xEnLinea(h, c, y);
    final r = pose.medio(Punto.rodillaIzq, Punto.rodillaDer);
    return r == null ? c.x : _xEnLinea(c, r, y);
  }

  /// Hasta dónde puede llegar el torso sin tocar los brazos, a la altura y.
  static (double?, double?) _limitesBrazos(PoseCuerpo pose, double y, double altoPx) {
    double? borde(Punto hombro, Punto codo, Punto muneca) {
      final h = pose[hombro], c = pose[codo], m = pose[muneca];
      if (h == null || c == null) return null;
      if (y < h.y) return null;
      final x = y <= c.y || m == null ? _xEnLinea(h, c, y) : _xEnLinea(c, m, y);
      return x;
    }

    final a = borde(Punto.hombroIzq, Punto.codoIzq, Punto.munecaIzq);
    final b = borde(Punto.hombroDer, Punto.codoDer, Punto.munecaDer);
    if (a == null || b == null) return (null, null);
    // El borde interno del brazo, no su centro
    final margen = altoPx * 0.025;
    return a < b ? (a + margen, b - margen) : (b + margen, a - margen);
  }

  static double _xEnLinea(PuntoPose a, PuntoPose b, double y) {
    if ((b.y - a.y).abs() < 1e-6) return (a.x + b.x) / 2;
    final t = ((y - a.y) / (b.y - a.y)).clamp(0.0, 1.0);
    return a.x + (b.x - a.x) * t;
  }
}

/// La máscara vista en las coordenadas de la pose.
class _Silueta {
  final MascaraCuerpo m;
  final double fx;
  final double fy;

  _Silueta(this.m, PoseCuerpo pose)
      : fx = m.ancho / pose.ancho,
        fy = m.alto / pose.alto;

  bool cuerpo(double x, double y) => m.esCuerpo((x * fx).floor(), (y * fy).floor());

  /// Ancho del cuerpo que pasa por (x, y) en la dirección (dx, dy), en
  /// píxeles de la pose. null si en ese punto no hay cuerpo.
  double? ancho(double x, double y, double dx, double dy, {required double maximo}) {
    if (!cuerpo(x, y)) return null;
    final paso = 1 / fx;
    double recorrer(double signo) {
      var d = 0.0;
      while (d < maximo && cuerpo(x + signo * dx * (d + paso), y + signo * dy * (d + paso))) {
        d += paso;
      }
      return d;
    }

    final total = recorrer(-1) + recorrer(1) + paso;
    return total >= maximo * 2 ? null : total;
  }

  /// Ancho horizontal del torso sin pasar de los brazos. Devuelve el ancho
  /// y si chocó con un brazo (medida dudosa).
  (double, bool)? anchoLimitado(double x, double y, double? izq, double? der) {
    if (!cuerpo(x, y)) return null;
    final paso = 1 / fx;
    var a = x, b = x;
    var choco = false;
    while (cuerpo(a - paso, y)) {
      if (izq != null && a - paso < izq) {
        choco = true;
        break;
      }
      a -= paso;
    }
    while (cuerpo(b + paso, y)) {
      if (der != null && b + paso > der) {
        choco = true;
        break;
      }
      b += paso;
    }
    return (b - a + paso, choco);
  }

  /// Fila más alta con cuerpo sobre la cabeza (en la columna de la nariz).
  double? coronilla(PuntoPose nariz, double estaturaPx) {
    final paso = 1 / fy;
    var y = nariz.y;
    if (!cuerpo(nariz.x, y)) return null;
    final limite = nariz.y - estaturaPx * 0.15;
    while (y - paso > limite && cuerpo(nariz.x, y - paso)) {
      y -= paso;
    }
    return y <= limite + paso ? null : y;
  }

  /// Subiendo por el centro desde las rodillas, la primera fila con cuerpo
  /// (donde se juntan las piernas).
  double? entrepierna(double x, {required double desde, required double hasta}) {
    final paso = 1 / fy;
    var y = desde;
    var huboHueco = false;
    while (y > hasta) {
      if (!cuerpo(x, y)) {
        huboHueco = true;
      } else if (huboHueco) {
        return y;
      }
      y -= paso;
    }
    return null;
  }

  /// Fila donde la cadera es más ancha, entre la cintura y la entrepierna.
  double? filaMasAncha(double x, double desde, double hasta) {
    double? mejorY;
    var mejor = 0.0;
    final paso = (hasta - desde) / 30;
    if (paso <= 0) return null;
    for (var y = desde + (hasta - desde) * 0.3; y < hasta - paso; y += paso) {
      final a = ancho(x, y, 1, 0, maximo: (hasta - desde) * 3);
      if (a != null && a > mejor) {
        mejor = a;
        mejorY = y;
      }
    }
    return mejorY;
  }
}

double _mediana(List<double> valores) {
  final v = [...valores]..sort();
  final n = v.length;
  return n.isOdd ? v[n ~/ 2] : (v[n ~/ 2 - 1] + v[n ~/ 2]) / 2;
}
