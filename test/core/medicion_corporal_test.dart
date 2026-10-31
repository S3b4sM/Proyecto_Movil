import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/core/catalogo_medidas.dart';
import 'package:modistapp/core/medicion_corporal.dart';
import 'package:modistapp/core/talla_sugerida.dart';
import 'package:modistapp/models/historial_medida.dart';

// Persona de 1,70 m de frente en una imagen de 400 x 400: mide 340 px
// (0,5 cm por píxel), con los pies en y = 380 y el centro en x = 200.
const _piso = 380.0;
const _alto = 340.0;
double _y(double fraccion) => _piso - fraccion * _alto;

PoseCuerpo _pose({double brazos = 56, double pies = 14, bool conPies = true, double hombros = 36}) {
  PuntoPose p(double x, double fraccion) => PuntoPose(200 + x, _y(fraccion));
  return PoseCuerpo({
    Punto.nariz: p(0, 0.91),
    Punto.ojoIzq: p(-6, 0.936),
    Punto.ojoDer: p(6, 0.936),
    Punto.hombroIzq: p(-hombros, 0.818),
    Punto.hombroDer: p(hombros, 0.818),
    Punto.codoIzq: p(-brazos + 10, 0.63),
    Punto.codoDer: p(brazos - 10, 0.63),
    Punto.munecaIzq: p(-brazos, 0.485),
    Punto.munecaDer: p(brazos, 0.485),
    Punto.caderaIzq: p(-17, 0.53),
    Punto.caderaDer: p(17, 0.53),
    Punto.rodillaIzq: p(-16, 0.285),
    Punto.rodillaDer: p(16, 0.285),
    if (conPies) ...{
      Punto.tobilloIzq: p(-pies, 0.039),
      Punto.tobilloDer: p(pies, 0.039),
      Punto.talonIzq: PuntoPose(200 - pies, 378),
      Punto.talonDer: PuntoPose(200 + pies, 378),
      Punto.pieIzq: PuntoPose(200 - pies - 4, _piso),
      Punto.pieDer: PuntoPose(200 + pies + 4, _piso),
    },
  }, ancho: 400, alto: 400);
}

/// Silueta: cabeza, torso de 60 px (30 cm) de ancho y dos piernas que se
/// separan en y = 225 (la entrepierna).
MascaraCuerpo _mascara() {
  const n = 400;
  final valores = List<double>.filled(n * n, 0);
  void rect(int x0, int x1, int y0, int y1) {
    for (var y = y0; y < y1; y++) {
      for (var x = x0; x < x1; x++) {
        valores[y * n + x] = 1;
      }
    }
  }

  rect(190, 210, 40, 100); // cabeza y cuello
  rect(170, 230, 100, 225); // torso
  rect(172, 196, 225, 380); // pierna izquierda
  rect(204, 228, 225, 380); // pierna derecha
  return MascaraCuerpo(n, n, valores);
}

void main() {
  group('Encuadre', () {
    test('calcula la estatura en píxeles desde los ojos y los pies', () {
      expect(_pose().estaturaPx, closeTo(_alto, 1));
    });

    test('de frente y bien ubicada: listo', () {
      expect(Medicion.revisarEncuadre(_pose(), lado: false), Indicacion.listo);
    });

    test('pide alejarse si no se ven los pies', () {
      expect(Medicion.revisarEncuadre(_pose(conPies: false), lado: false), Indicacion.alejate);
    });

    test('pide separar los brazos si están pegados al cuerpo', () {
      expect(Medicion.revisarEncuadre(_pose(brazos: 20), lado: false), Indicacion.abreBrazos);
    });

    test('en la toma de lado pide girar si sigue de frente', () {
      expect(Medicion.revisarEncuadre(_pose(), lado: true), Indicacion.giraDeLado);
      expect(Medicion.revisarEncuadre(_pose(hombros: 4), lado: true), Indicacion.listo);
    });

    test('sin persona', () {
      expect(Medicion.revisarEncuadre(null, lado: false), Indicacion.sinPersona);
    });
  });

  group('Largos de frente', () {
    test('manga, pantalón y hombros en cm', () {
      final toma = Medicion.analizar(_pose(), null, estaturaCm: 170, lado: false)!;
      // Hombro -> codo -> muñeca, a 0,5 cm por píxel, más 1,5 cm
      final manga = (PuntoPose(36, _y(0.818)).distancia(PuntoPose(46, _y(0.63))) +
                  PuntoPose(46, _y(0.63)).distancia(PuntoPose(56, _y(0.485)))) *
              0.5 +
          1.5;
      expect(toma.largos['largo_manga'], closeTo(manga, 0.1));
      expect(toma.largos['hombros'], closeTo(72 * 0.5 * 1.08, 0.1));
      // De la cintura al suelo
      expect(toma.largos['largo_pantalon'], closeTo(107, 2));
    });

    test('con la silueta encuentra la entrepierna y el ancho de la cintura', () {
      final toma = Medicion.analizar(_pose(), _mascara(), estaturaCm: 170, lado: false)!;
      expect(toma.entrepiernaVisible, isTrue);
      // Del tobillo (y ≈ 366.7) a la entrepierna (y = 224), a 0,5 cm por píxel
      expect(toma.largos['entrepierna'], closeTo((366.7 - 224) * 0.5, 1));
      expect(toma.anchos['cintura'], closeTo(30, 1));
      expect(toma.dudosos, isEmpty);
      expect(toma.alturas['cintura'], inInclusiveRange(0.55, 0.7));
    });
  });

  group('Combinar tomas', () {
    test('contorno como elipse con el ancho de frente y el fondo de lado', () {
      final medidas = Medicion.combinar(
        genero: MeasuresCatalog.dama,
        frente: const [
          AnalisisToma(anchos: {'cintura': 28}),
          AnalisisToma(anchos: {'cintura': 29}),
          AnalisisToma(anchos: {'cintura': 27}),
        ],
        lado: const [AnalisisToma(anchos: {'cintura': 20})],
      );
      final esperado = Medicion.perimetroElipse(14, 10);
      expect(medidas['cintura']!.valor, closeTo(esperado, 0.5));
      expect(medidas['cintura']!.confianza, Confianza.media);
    });

    test('sin la toma de lado no inventa contornos', () {
      final medidas = Medicion.combinar(
        genero: MeasuresCatalog.dama,
        frente: const [AnalisisToma(largos: {'largo_manga': 58.3}, anchos: {'cintura': 28})],
      );
      expect(medidas.containsKey('cintura'), isFalse);
      expect(medidas['largo_manga']!.valor, 58.5);
      expect(medidas['largo_manga']!.confianza, Confianza.alta);
    });

    test('el busto de frente es el pecho del caballero', () {
      final medidas = Medicion.combinar(
        genero: MeasuresCatalog.caballero,
        frente: const [AnalisisToma(anchos: {'busto': 34})],
        lado: const [AnalisisToma(anchos: {'busto': 24})],
      );
      expect(medidas.containsKey('pecho'), isTrue);
      expect(medidas.containsKey('busto'), isFalse);
    });

    test('perímetro de un círculo', () {
      expect(Medicion.perimetroElipse(10, 10), closeTo(62.83, 0.01));
    });
  });

  group('Talla sugerida', () {
    test('dama', () {
      expect(TallaSugerida.calcular(MeasuresCatalog.dama, {'busto': '92', 'cintura': '74', 'cadera': '100'})?.talla, 'M');
    });

    test('caballero con dos medidas', () {
      final t = TallaSugerida.calcular(MeasuresCatalog.caballero, {'pecho': '108', 'cintura': '94'})!;
      expect(t.talla, 'L');
      expect(t.basadaEn, ['Pecho', 'Cintura']);
    });

    test('sin medidas de referencia no sugiere', () {
      expect(TallaSugerida.calcular(MeasuresCatalog.dama, {'largo_manga': '58'}), isNull);
    });
  });

  test('cambios del historial: compara con el último valor distinto', () {
    final cambios = CambioMedida.recientes([
      RegistroMedida(fichaId: 'a', clave: 'cintura', valor: '70', fecha: DateTime(2026, 3, 1)),
      RegistroMedida(fichaId: 'a', clave: 'cintura', valor: '72.5', fecha: DateTime(2026, 5, 1)),
      RegistroMedida(fichaId: 'a', clave: 'cintura', valor: '71', fecha: DateTime(2026, 6, 1)),
      RegistroMedida(fichaId: 'a', clave: 'cadera', valor: '98', fecha: DateTime(2026, 3, 1)),
    ]);
    expect(cambios.single.texto, '−1.5');
    expect(cambios.single.desde, DateTime(2026, 5, 1));
  });
}
