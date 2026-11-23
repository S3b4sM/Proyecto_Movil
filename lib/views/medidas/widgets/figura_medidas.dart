import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/app_colors.dart';
import '../../../core/catalogo_medidas.dart';

part 'animacion_medida.dart';

/// Figura de dama o caballero. Solo se resalta la línea de la medida
/// [seleccionada], que se dibuja con una animación corta. Al tocar el
/// cuerpo cerca de una medida se llama a [onSeleccionar].
class FiguraMedidas extends StatelessWidget {
  final String genero;

  /// Medidas que se pueden tocar en la figura.
  final List<String> claves;
  final String? seleccionada;

  /// Texto opcional junto a la línea seleccionada (por ejemplo "38 cm").
  final Map<String, String> valores;
  final ValueChanged<String>? onSeleccionar;

  const FiguraMedidas({
    super.key,
    required this.genero,
    required this.claves,
    this.seleccionada,
    this.valores = const {},
    this.onSeleccionar,
  });

  @override
  Widget build(BuildContext context) {
    final cuerpo = _Cuerpo(genero);
    return LayoutBuilder(
      builder: (context, r) {
        final tamano = Size(r.maxWidth, r.maxHeight);
        final transformacion = _Transformacion(tamano);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: onSeleccionar == null
              ? null
              : (d) {
                  final p = transformacion.aDiseno(d.localPosition);
                  final clave = cuerpo.guiaEn(p, claves);
                  if (clave != null) onSeleccionar!(clave);
                },
          child: TweenAnimationBuilder<double>(
            key: ValueKey(seleccionada),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
            builder: (context, progreso, _) => CustomPaint(
              size: tamano,
              painter: _PintorFigura(
                cuerpo: cuerpo,
                claves: claves,
                seleccionada: seleccionada,
                valores: valores,
                progreso: progreso,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// La figura se diseña en un lienzo de 200 x 440 con el centro en x = 100.
class _Transformacion {
  static const ancho = 200.0;
  static const alto = 440.0;
  final double escala;
  final Offset origen;

  factory _Transformacion(Size s) {
    final escala = math.min(s.width / ancho, s.height / alto);
    return _Transformacion._(
      escala,
      Offset((s.width - ancho * escala) / 2, (s.height - alto * escala) / 2),
    );
  }

  const _Transformacion._(this.escala, this.origen);

  Offset aDiseno(Offset p) => (p - origen) / escala;
}

class _Guia {
  /// Línea de un largo (polilínea) o centro y radios de un contorno.
  final List<Offset> puntos;
  final Offset? centro;
  final double rx;
  final double ry;

  /// Se mide por la espalda: se dibuja punteada.
  final bool espalda;

  const _Guia.largo(this.puntos, {this.espalda = false})
      : centro = null,
        rx = 0,
        ry = 0;

  const _Guia.contorno(Offset this.centro, this.rx, [this.ry = 4])
      : puntos = const [],
        espalda = false;

  bool get esContorno => centro != null;

  Offset get ancla {
    if (esContorno) return centro! + Offset(rx + 9, 0);
    if (puntos.length == 2) return Offset.lerp(puntos.first, puntos.last, 0.5)!;
    return puntos[puntos.length ~/ 2];
  }

  double distancia(Offset p) {
    var d = (p - ancla).distance;
    if (esContorno) {
      final c = centro!;
      if ((p.dy - c.dy).abs() <= ry + 6 && (p.dx - c.dx).abs() <= rx + 4) d = math.min(d, (p.dy - c.dy).abs());
      return d;
    }
    for (var i = 0; i < puntos.length - 1; i++) {
      d = math.min(d, _distanciaSegmento(p, puntos[i], puntos[i + 1]));
    }
    return d;
  }

  static double _distanciaSegmento(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final largo2 = ab.distanceSquared;
    if (largo2 == 0) return (p - a).distance;
    final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / largo2).clamp(0.0, 1.0);
    return (p - (a + ab * t)).distance;
  }
}

/// Proporciones de la figura y la guía de cada medida.
class _Cuerpo {
  final bool dama;

  /// Mitad del ancho de hombros, busto, cintura y cadera.
  final double hs, b, w, h;
  late final Map<String, _Guia> guias = _crearGuias();

  _Cuerpo(String genero)
      : dama = genero == MeasuresCatalog.dama,
        hs = genero == MeasuresCatalog.dama ? 37 : 44,
        b = genero == MeasuresCatalog.dama ? 35 : 37,
        w = genero == MeasuresCatalog.dama ? 25 : 31,
        h = genero == MeasuresCatalog.dama ? 38 : 34;

  static const c = 100.0;

  Offset p(double x, double y) => Offset(c + x, y);

  // Brazo derecho: hombro, codo, muñeca y mano
  List<Offset> brazo(double lado) => [
        p(lado * (hs - 5), 75),
        p(lado * (hs + 11), 146),
        p(lado * (hs + 20), 208),
        p(lado * (hs + 24), 232),
      ];

  Path silueta() {
    // Lado derecho, de la cabeza a la entrepierna
    final derecha = <Offset>[
      const Offset(8, 46),
      const Offset(9, 57),
      Offset(hs - 14, 63),
      Offset(hs, 72),
      Offset(hs - 3, 86),
      Offset(hs - 7, 96),
      Offset(b, 112),
      Offset(b - 2, 126),
      Offset(w, 150),
      Offset((w + h) / 2 + 1, 170),
      Offset(h, 190),
      Offset(h - 2, 220),
      Offset(h - 9, 262),
      const Offset(20, 300),
      const Offset(19, 338),
      const Offset(11, 402),
      const Offset(21, 422),
      const Offset(15, 430),
      const Offset(4, 428),
      const Offset(5, 402),
      const Offset(7, 340),
      const Offset(6, 300),
      const Offset(4, 260),
      const Offset(1.5, 222),
    ];
    final puntos = [
      for (final o in derecha) p(o.dx, o.dy),
      for (final o in derecha.reversed) p(-o.dx, o.dy),
    ];
    return _curva(puntos, cerrada: true);
  }

  /// Curva suave que pasa por los puntos (Catmull-Rom).
  static Path _curva(List<Offset> pts, {bool cerrada = false}) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    final n = pts.length;
    final tramos = cerrada ? n : n - 1;
    Offset en(int i) => cerrada ? pts[(i + n) % n] : pts[i.clamp(0, n - 1)];
    for (var i = 0; i < tramos; i++) {
      final p0 = en(i - 1), p1 = en(i), p2 = en(i + 1), p3 = en(i + 2);
      final c1 = p1 + (p2 - p0) / 6;
      final c2 = p2 - (p3 - p1) / 6;
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    if (cerrada) path.close();
    return path;
  }

  Map<String, _Guia> _crearGuias() {
    final brazoDer = brazo(1);
    final fuera = const Offset(9, -3);
    final piernaDer = (h + 1) / 2;
    return {
      'estatura': _Guia.largo([p(-94, 4), p(-94, 430)]),
      'cuello': _Guia.contorno(p(0, 55), 10),
      'hombros': _Guia.largo([p(-hs, 66), p(hs, 66)], espalda: true),
      'largo_hombro': _Guia.largo([p(9, 57), p(hs, 70)]),
      'pecho': _Guia.contorno(p(0, 112), b),
      'busto': _Guia.contorno(p(0, 112), b),
      'bajo_busto': _Guia.contorno(p(0, 127), b - 3),
      'altura_busto': _Guia.largo([p(-9, 59), p(-b * 0.5, 112)]),
      'separacion_busto': _Guia.largo([p(-b * 0.5, 117), p(b * 0.5, 117)]),
      'talle_delantero': _Guia.largo([p(12, 60), p(b * 0.55, 112), p(w * 0.6, 150)]),
      'talle_espalda': _Guia.largo([p(0, 60), p(0, 150)], espalda: true),
      'espalda': _Guia.largo([p(-hs + 9, 96), p(hs - 9, 96)], espalda: true),
      'cintura': _Guia.contorno(p(0, 150), w),
      'abdomen': _Guia.contorno(p(0, 163), w + 2),
      'cintura_pantalon': _Guia.contorno(p(0, 173), (w + h) / 2),
      'altura_cadera': _Guia.largo([p(-h - 10, 150), p(-h - 10, 190)]),
      'cadera': _Guia.contorno(p(0, 190), h),
      'tiro': _Guia.largo([p(h + 9, 150), p(h + 9, 220)]),
      'muslo': _Guia.contorno(p(piernaDer, 234), piernaDer - 3),
      'rodilla': _Guia.contorno(p(13, 300), 8),
      'tobillo': _Guia.contorno(p(8, 400), 4.5),
      'bota': _Guia.contorno(p(-11, 422), 10),
      'entrepierna': _Guia.largo([p(-2, 224), p(-5, 402)]),
      'largo_pantalon': _Guia.largo([p(-h - 4, 150), p(-h - 3, 220), p(-24, 300), p(-14, 428)]),
      'sisa': _Guia.contorno(p(hs - 5, 84), 7, 13),
      'largo_manga': _Guia.largo([for (final o in brazoDer.take(3)) o + fuera]),
      'largo_manga_corta': _Guia.largo([
        brazoDer[0] + fuera,
        Offset.lerp(brazoDer[0], brazoDer[1], 0.5)! + fuera,
      ]),
      'largo_manga_3_4': _Guia.largo([
        brazoDer[0] + fuera,
        brazoDer[1] + fuera,
        Offset.lerp(brazoDer[1], brazoDer[2], 0.35)! + fuera,
      ]),
      'escote': _Guia.largo([p(0, 58), p(0, 92)]),
      'contorno_brazo': _Guia.contorno(Offset.lerp(brazoDer[0], brazoDer[1], 0.42)!, 9),
      'puno': _Guia.contorno(brazoDer[2], 6, 3),
      'largo_camisa': _Guia.largo([p(-7, 60), p(-7, 232)]),
      'largo_saco': _Guia.largo([p(-15, 60), p(-15, 246)], espalda: true),
      'largo_chaleco': _Guia.largo([p(7, 60), p(7, 202)]),
      'largo_blusa': _Guia.largo([p(-8, 62), p(-8, 206)]),
      'largo_falda': _Guia.largo([p(-h + 6, 150), p(-h + 1, 322)]),
      'largo_vestido': _Guia.largo([p(9, 62), p(11, 332)]),
    };
  }

  /// La medida más cercana al punto tocado, o null si no hay ninguna cerca.
  String? guiaEn(Offset punto, List<String> claves) {
    String? mejor;
    var menor = 14.0;
    for (final clave in claves) {
      final guia = guias[clave];
      if (guia == null) continue;
      final d = guia.distancia(punto);
      if (d < menor) {
        menor = d;
        mejor = clave;
      }
    }
    return mejor;
  }
}

class _PintorFigura extends CustomPainter {
  final _Cuerpo cuerpo;
  final List<String> claves;
  final String? seleccionada;
  final Map<String, String> valores;

  /// De 0 a 1 mientras se dibuja la línea seleccionada.
  final double progreso;

  _PintorFigura({
    required this.cuerpo,
    required this.claves,
    required this.seleccionada,
    required this.valores,
    required this.progreso,
  });

  static const _piel = Color(0xFFF1EAE2);
  static const _contornoPiel = Color(0xFFC9B8A6);

  @override
  void paint(Canvas canvas, Size size) {
    final t = _Transformacion(size);
    canvas.save();
    canvas.translate(t.origen.dx, t.origen.dy);
    canvas.scale(t.escala);

    _pintarCuerpo(canvas);

    final clave = seleccionada;
    final guia = clave != null && claves.contains(clave) ? cuerpo.guias[clave] : null;
    if (guia != null) {
      _pintarGuia(canvas, guia);
      final valor = valores[clave];
      if (valor != null && progreso > 0.6) _pintarValor(canvas, guia, valor);
    }
    canvas.restore();
  }

  void _pintarCuerpo(Canvas canvas) {
    final relleno = Paint()..color = _piel;
    final borde = Paint()
      ..color = _contornoPiel
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    // Brazos detrás del torso: borde y relleno con trazo grueso
    for (final lado in [-1.0, 1.0]) {
      final b = cuerpo.brazo(lado);
      for (final (desde, hasta, grosor) in [(b[0], b[1], 17.0), (b[1], b[2], 12.5)]) {
        canvas.drawLine(desde, hasta, Paint()
          ..color = _contornoPiel
          ..strokeWidth = grosor + 2.8
          ..strokeCap = StrokeCap.round);
      }
      canvas.drawOval(Rect.fromCenter(center: b[3], width: 13, height: 22), borde);
      for (final (desde, hasta, grosor) in [(b[0], b[1], 17.0), (b[1], b[2], 12.5)]) {
        canvas.drawLine(desde, hasta, Paint()
          ..color = _piel
          ..strokeWidth = grosor
          ..strokeCap = StrokeCap.round);
      }
      canvas.drawOval(Rect.fromCenter(center: b[3], width: 13, height: 22), relleno);
    }

    final cuerpoPath = cuerpo.silueta();
    canvas.drawPath(cuerpoPath, relleno);
    canvas.drawPath(cuerpoPath, borde);

    // Cabeza (y moño para dama)
    if (cuerpo.dama) {
      canvas.drawCircle(const Offset(100, 6), 8, Paint()..color = _contornoPiel);
    }
    final cabeza = Rect.fromCenter(center: const Offset(100, 26), width: 34, height: 42);
    canvas.drawOval(cabeza, relleno);
    canvas.drawOval(cabeza, borde);
  }

  void _pintarGuia(Canvas canvas, _Guia guia) {
    // Halo suave debajo y la línea dorada encima
    for (final (color, grosor) in [
      (AppColors.gold.withValues(alpha: 0.3), 8.0),
      (AppColors.goldDark, 2.6),
    ]) {
      final pincel = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = grosor
        ..strokeCap = StrokeCap.round;

      if (guia.esContorno) {
        final rect = Rect.fromCenter(center: guia.centro!, width: guia.rx * 2, height: guia.ry * 2);
        // Mitad de adelante sólida, la de atrás tenue; se cierra desde el costado
        canvas.drawArc(rect, 0, math.pi * progreso, false, pincel);
        canvas.drawArc(rect, math.pi, math.pi * progreso, false, Paint()
          ..color = color.withValues(alpha: color.a * 0.4)
          ..style = PaintingStyle.stroke
          ..strokeWidth = grosor * 0.8);
        continue;
      }

      final path = _Cuerpo._curva(guia.puntos);
      for (final metrica in path.computeMetrics()) {
        final hasta = metrica.length * progreso;
        if (guia.espalda) {
          // Punteada: se mide por la espalda
          for (var d = 0.0; d < hasta; d += 7) {
            canvas.drawPath(metrica.extractPath(d, math.min(d + 4, hasta)), pincel);
          }
        } else {
          canvas.drawPath(metrica.extractPath(0, hasta), pincel);
        }
      }
    }
    if (guia.esContorno || progreso < 1) return;

    // Topes en los extremos
    final tope = Paint()
      ..color = AppColors.goldDark
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    for (final (punto, vecino) in [
      (guia.puntos.first, guia.puntos[1]),
      (guia.puntos.last, guia.puntos[guia.puntos.length - 2]),
    ]) {
      final dir = punto - vecino;
      final normal = Offset(-dir.dy, dir.dx) / dir.distance * 4;
      canvas.drawLine(punto - normal, punto + normal, tope);
    }
  }

  void _pintarValor(Canvas canvas, _Guia guia, String valor) {
    if (guia.esContorno) {
      // Centrado debajo del contorno, sin tapar los brazos
      final abajo = guia.centro! + Offset(0, guia.ry + 10);
      _etiqueta(canvas, valor, abajo, null);
      return;
    }
    final ancla = guia.ancla;
    final derecha = ancla.dx < 150;
    _etiqueta(canvas, valor, ancla + Offset(derecha ? 8 : -8, ancla.dy > 40 ? -14 : 14), derecha);
  }

  /// Etiqueta dorada a la derecha o izquierda de [ancla], o centrada si
  /// [derecha] es null.
  void _etiqueta(Canvas canvas, String texto, Offset ancla, bool? derecha) {
    final tp = TextPainter(
      text: TextSpan(
        text: texto,
        style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final x = switch (derecha) {
      null => ancla.dx - tp.width / 2 - 5,
      true => ancla.dx,
      false => ancla.dx - tp.width - 10,
    };
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(x.clamp(0, 200 - tp.width - 10), ancla.dy - tp.height / 2 - 3, tp.width + 10, tp.height + 6),
      const Radius.circular(6),
    );
    canvas.drawRRect(rect, Paint()..color = AppColors.goldDark.withValues(alpha: ((progreso - 0.6) / 0.4).clamp(0, 1)));
    tp.paint(canvas, Offset(rect.left + 5, rect.top + 3));
  }

  @override
  bool shouldRepaint(_PintorFigura old) =>
      old.seleccionada != seleccionada ||
      old.progreso != progreso ||
      old.claves != claves ||
      old.valores != valores ||
      old.cuerpo.dama != cuerpo.dama;
}
