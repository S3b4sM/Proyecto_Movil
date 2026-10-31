part of 'figura_medidas.dart';

/// Animación de cómo tomarse una medida: una figura ilustrada de dama o
/// caballero con la ropa en los colores de la app y una cinta métrica que
/// rodea el contorno o recorre el largo, en bucle.
class AnimacionMedida extends StatefulWidget {
  final String genero;
  final String clave;

  const AnimacionMedida({super.key, required this.genero, required this.clave});

  /// Si la medida tiene animación (todas las del catálogo la tienen).
  static bool tiene(String clave) => _Cuerpo(MeasuresCatalog.dama).guias.containsKey(clave);

  @override
  State<AnimacionMedida> createState() => _AnimacionMedidaState();
}

class _AnimacionMedidaState extends State<AnimacionMedida> with SingleTickerProviderStateMixin {
  late final AnimationController _ciclo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Con las animaciones del sistema apagadas se muestra la cinta puesta
    if (MediaQuery.disableAnimationsOf(context)) {
      _ciclo
        ..stop()
        ..value = 0.75;
    } else if (!_ciclo.isAnimating) {
      _ciclo.repeat();
    }
  }

  @override
  void dispose() {
    _ciclo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cuerpo = _Cuerpo(widget.genero);
    final guia = cuerpo.guias[widget.clave];
    if (guia == null) return const SizedBox.shrink();
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _PintorAnimacion(cuerpo: cuerpo, guia: guia, ciclo: _ciclo),
      ),
    );
  }
}

class _PintorAnimacion extends CustomPainter {
  final _Cuerpo cuerpo;
  final _Guia guia;
  final Animation<double> ciclo;

  _PintorAnimacion({required this.cuerpo, required this.guia, required this.ciclo}) : super(repaint: ciclo);

  static const _piel = Color(0xFFF6D5B8);
  static const _pielSombra = Color(0xFFE2B48F);
  static const _cabello = Color(0xFF4A3426);
  static const _cinta = Color(0xFFFFFCF5);

  /// Tramo [desde]-[hasta] del ciclo llevado a 0..1.
  double _tramo(double desde, double hasta, [Curve curva = Curves.linear]) =>
      curva.transform(((ciclo.value - desde) / (hasta - desde)).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final fondo = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18));
    canvas.drawRRect(fondo, Paint()..color = AppColors.cream);
    canvas.save();
    canvas.clipRRect(fondo);
    canvas.drawCircle(
      size.center(Offset.zero),
      size.shortestSide * 0.42,
      Paint()..color = AppColors.lightGreen,
    );

    // Encuadre: la zona de la medida con aire alrededor, debajo del consejo
    const arriba = 36.0;
    final area = Size(size.width, size.height - arriba);
    final zona = _zona();
    var ancho = math.max(zona.width + 48, 100.0);
    var alto = math.max(zona.height + 48, 100.0);
    if (ancho / alto < area.aspectRatio) {
      ancho = alto * area.aspectRatio;
    } else {
      alto = ancho / area.aspectRatio;
    }
    final escala = area.width / ancho;
    canvas.save();
    canvas.translate(area.width / 2, arriba + area.height / 2);
    canvas.scale(escala);
    canvas.translate(-zona.center.dx, -zona.center.dy);

    _pintarCuerpo(canvas);
    final opacidad = _tramo(0, 0.12) * (1 - _tramo(0.9, 1));
    if (guia.esContorno) {
      _pintarContorno(canvas, opacidad);
    } else {
      _pintarLargo(canvas, opacidad);
    }
    canvas.restore();

    _pintarConsejo(canvas);
    canvas.restore();
  }

  Rect _zona() {
    if (guia.esContorno) {
      return Rect.fromCenter(center: guia.centro!, width: guia.rx * 2, height: guia.ry * 2);
    }
    return guia.puntos
        .skip(1)
        .fold(Rect.fromPoints(guia.puntos.first, guia.puntos.first), (r, p) => r.expandToInclude(Rect.fromPoints(p, p)));
  }

  // ---------------------------------------------------------------- figura

  void _pintarCuerpo(Canvas canvas) {
    final piel = Paint()..color = _piel;
    final sombra = Paint()
      ..color = _pielSombra
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    // Brazos (detrás del torso), con manga corta para caballero
    for (final lado in [-1.0, 1.0]) {
      final b = cuerpo.brazo(lado);
      for (final (desde, hasta, grosor) in [(b[0], b[1], 16.0), (b[1], b[2], 11.5)]) {
        canvas.drawLine(desde, hasta, Paint()
          ..color = _piel
          ..strokeWidth = grosor
          ..strokeCap = StrokeCap.round);
      }
      canvas.drawOval(Rect.fromCenter(center: b[3], width: 12, height: 20), piel);
      if (!cuerpo.dama) {
        canvas.drawLine(b[0], Offset.lerp(b[0], b[1], 0.42)!, Paint()
          ..color = AppColors.accentGreen
          ..strokeWidth = 19
          ..strokeCap = StrokeCap.round);
      }
    }

    final silueta = cuerpo.silueta();
    canvas.drawPath(silueta, piel);

    // Ropa recortada a la silueta: blusa corta y falda / camiseta y pantalón
    canvas.save();
    canvas.clipPath(silueta);
    final c = _Cuerpo.c;
    if (cuerpo.dama) {
      canvas.drawRect(Rect.fromLTRB(c - 60, 63, c + 60, 134), Paint()..color = AppColors.accentGreen);
    } else {
      canvas.drawRect(Rect.fromLTRB(c - 60, 63, c + 60, 182), Paint()..color = AppColors.accentGreen);
      canvas.drawRect(Rect.fromLTRB(c - 60, 180, c + 60, 414), Paint()..color = AppColors.goldDark);
      // Separación de las piernas y cinturón
      canvas.drawLine(Offset(c, 222), Offset(c, 414), Paint()
        ..color = AppColors.primaryGreen.withValues(alpha: 0.25)
        ..strokeWidth = 1.2);
      canvas.drawRect(Rect.fromLTRB(c - 60, 178, c + 60, 183), Paint()..color = AppColors.primaryGreen);
    }
    // Cuello de la prenda
    canvas.drawOval(Rect.fromCenter(center: Offset(c, 60), width: 24, height: 16), piel);
    // Sombra suave de un costado
    canvas.drawRect(
      Rect.fromLTRB(c + cuerpo.b - 6, 60, c + 80, 440),
      Paint()..color = AppColors.primaryGreen.withValues(alpha: 0.07),
    );
    canvas.restore();

    if (cuerpo.dama) {
      final w = cuerpo.w, h = cuerpo.h;
      final falda = Path()
        ..moveTo(c - w - 1, 160)
        ..lineTo(c + w + 1, 160)
        ..quadraticBezierTo(c + h + 4, 186, c + h + 9, 252)
        ..quadraticBezierTo(c, 258, c - h - 9, 252)
        ..quadraticBezierTo(c - h - 4, 186, c - w - 1, 160)
        ..close();
      canvas.drawPath(falda, Paint()..color = AppColors.gold);
      canvas.drawLine(Offset(c - w - 1, 161), Offset(c + w + 1, 161), Paint()
        ..color = AppColors.goldDark
        ..strokeWidth = 2.5);
    }
    canvas.drawPath(silueta, sombra);

    // Cabeza y cabello
    if (cuerpo.dama) canvas.drawCircle(Offset(c, 5), 9, Paint()..color = _cabello);
    final cabeza = Rect.fromCenter(center: Offset(c, 26), width: 34, height: 42);
    canvas.drawOval(cabeza, piel);
    canvas.drawArc(
      Rect.fromCenter(center: Offset(c, cuerpo.dama ? 24 : 20), width: 37, height: cuerpo.dama ? 36 : 28),
      math.pi,
      math.pi,
      true,
      Paint()..color = _cabello,
    );
    // Ojos cerrados, mejillas y sonrisa
    final trazo = Paint()
      ..color = _cabello
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    for (final x in [-6.5, 6.5]) {
      canvas.drawArc(Rect.fromCenter(center: Offset(c + x, 27), width: 5, height: 3), 0, math.pi, false, trazo);
      canvas.drawCircle(Offset(c + x * 1.3, 33), 2.6, Paint()..color = const Color(0xFFF2A99B).withValues(alpha: 0.55));
    }
    canvas.drawArc(
      Rect.fromCenter(center: Offset(c, 35), width: 7, height: 4),
      0.2,
      math.pi - 0.4,
      false,
      trazo..color = AppColors.goldDark,
    );
  }

  // ----------------------------------------------------------------- cinta

  void _pintarContorno(Canvas canvas, double opacidad) {
    final centro = guia.centro!;
    final rx = guia.rx;
    final ry = math.max(guia.ry, rx * 0.3);
    final rect = Rect.fromCenter(center: centro, width: rx * 2, height: ry * 2);
    Offset punto(double a) => centro + Offset(rx * math.cos(a), ry * math.sin(a));

    // La cinta pasa por detrás y las dos puntas se cruzan adelante
    _pintarCinta(canvas, Path()..addArc(rect, math.pi, math.pi), opacidad * 0.45);
    final avance = _tramo(0.12, 0.62, Curves.easeInOutCubic);
    final derecha = avance * (math.pi / 2 + 0.38);
    final izquierda = math.pi - avance * (math.pi / 2 + 0.38);
    _pintarCinta(canvas, Path()..addArc(rect, math.pi, izquierda - math.pi), opacidad);
    _pintarCinta(canvas, Path()..addArc(rect, 0, derecha), opacidad);

    final grosor = math.min(1.0, rx / 12);
    _mano(canvas, punto(derecha) + const Offset(2, 3), 0.5, opacidad, grosor);
    _mano(canvas, punto(izquierda) + const Offset(-2, 3), -0.5, opacidad, grosor);
    _listo(canvas, centro + Offset(0, ry + 9), opacidad);
  }

  void _pintarLargo(Canvas canvas, double opacidad) {
    final path = _Cuerpo._curva(guia.puntos);
    final metrica = path.computeMetrics().first;
    final avance = _tramo(0.12, 0.62, Curves.easeInOutCubic);
    final largo = math.max(metrica.length * avance, 0.5);
    _pintarCinta(canvas, metrica.extractPath(0, largo), opacidad);

    final inicio = metrica.getTangentForOffset(0)!;
    final fin = metrica.getTangentForOffset(largo)!;
    _mano(canvas, inicio.position, -inicio.angle, opacidad, 1);
    _mano(canvas, fin.position, -fin.angle, opacidad, 1);
    final normal = Offset(-fin.vector.dy, fin.vector.dx);
    _listo(canvas, metrica.getTangentForOffset(metrica.length)!.position + normal * 10, opacidad);
  }

  /// Cinta métrica a lo largo de [path], con sus marcas.
  void _pintarCinta(Canvas canvas, Path path, double opacidad) {
    if (opacidad <= 0) return;
    canvas.drawPath(path, Paint()
      ..color = AppColors.goldDark.withValues(alpha: 0.55 * opacidad)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.2
      ..strokeCap = StrokeCap.butt);
    canvas.drawPath(path, Paint()
      ..color = _cinta.withValues(alpha: opacidad)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.butt);
    final marca = Paint()
      ..color = AppColors.goldDark.withValues(alpha: opacidad)
      ..strokeWidth = 0.5;
    for (final m in path.computeMetrics()) {
      var i = 0;
      for (var d = 1.0; d < m.length; d += 1.6, i++) {
        final t = m.getTangentForOffset(d)!;
        final normal = Offset(-t.vector.dy, t.vector.dx);
        final borde = t.position - normal * 2.5;
        canvas.drawLine(borde, borde + normal * (i % 5 == 0 ? 2.6 : 1.3), marca);
      }
    }
  }

  void _mano(Canvas canvas, Offset punto, double angulo, double opacidad, double tamano) {
    if (opacidad <= 0) return;
    canvas.save();
    canvas.translate(punto.dx, punto.dy);
    canvas.rotate(angulo);
    canvas.scale(math.max(tamano, 0.55));
    final piel = Paint()..color = _piel.withValues(alpha: opacidad);
    final borde = Paint()
      ..color = _pielSombra.withValues(alpha: opacidad)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    final palma = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 10, height: 7.5), const Radius.circular(3.5));
    final pulgar = Rect.fromCenter(center: const Offset(-1.5, -4), width: 5, height: 3.4);
    canvas.drawRRect(palma, piel);
    canvas.drawRRect(palma, borde);
    canvas.drawOval(pulgar, piel);
    canvas.drawOval(pulgar, borde);
    canvas.restore();
  }

  /// Visto dorado cuando la cinta queda en su lugar.
  void _listo(Canvas canvas, Offset punto, double opacidad) {
    final aparece = _tramo(0.62, 0.74, Curves.easeOutBack);
    if (aparece <= 0 || opacidad <= 0) return;
    canvas.save();
    canvas.translate(punto.dx, punto.dy);
    canvas.scale(aparece);
    canvas.drawCircle(Offset.zero, 6, Paint()..color = AppColors.goldDark.withValues(alpha: opacidad));
    canvas.drawPath(
      Path()
        ..moveTo(-2.6, 0.2)
        ..lineTo(-0.6, 2.2)
        ..lineTo(2.8, -1.8),
      Paint()
        ..color = Colors.white.withValues(alpha: opacidad)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  /// Consejo corto en la esquina, en pixeles de pantalla.
  void _pintarConsejo(Canvas canvas) {
    final texto = guia.esContorno
        ? 'Ajustada, sin apretar'
        : guia.espalda
            ? 'Por la espalda'
            : 'De punta a punta';
    final tp = TextPainter(
      text: TextSpan(
        text: texto,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(12, 12, tp.width + 20, tp.height + 10),
      const Radius.circular(20),
    );
    canvas.drawRRect(rect, Paint()..color = AppColors.primaryGreen.withValues(alpha: 0.9));
    tp.paint(canvas, Offset(rect.left + 10, rect.top + 5));
  }

  @override
  bool shouldRepaint(_PintorAnimacion old) => old.guia != guia || old.cuerpo.dama != cuerpo.dama;
}
