import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import '../../core/app_tema.dart';
import '../../shared/widgets/marca.dart';

/// Se pone en true cuando la app ya sabe qué mostrar (login o el inicio de
/// cada rol); la pantalla de entrada espera esto para desaparecer.
final ValueNotifier<bool> appLista = ValueNotifier(false);

/// Pantalla de entrada encima de la app: se muestra al abrirla y se
/// desvanece cuando pasó un mínimo de tiempo y la sesión ya cargó.
class PuertaSplash extends StatefulWidget {
  final Widget child;

  const PuertaSplash({super.key, required this.child});

  @override
  State<PuertaSplash> createState() => _PuertaSplashState();
}

class _PuertaSplashState extends State<PuertaSplash> {
  static const _minimo = Duration(milliseconds: 2600);
  bool _tiempoCumplido = false;
  bool _oculta = false;
  bool _quitada = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(_minimo, () {
      if (!mounted) return;
      _tiempoCumplido = true;
      _revisar();
    });
    appLista.addListener(_revisar);
  }

  @override
  void dispose() {
    appLista.removeListener(_revisar);
    super.dispose();
  }

  void _revisar() {
    if (_tiempoCumplido && appLista.value && !_oculta && mounted) setState(() => _oculta = true);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (!_quitada)
          IgnorePointer(
            ignoring: _oculta,
            child: AnimatedOpacity(
              opacity: _oculta ? 0 : 1,
              duration: const Duration(milliseconds: 550),
              curve: Curves.easeOut,
              onEnd: () => setState(() => _quitada = true),
              child: SplashView(lista: _oculta),
            ),
          ),
      ],
    );
  }
}

/// Pantalla de entrada: logo, "MODISTAPP", la frase de la marca y la
/// barrita de carga sobre verde musgo.
class SplashView extends StatefulWidget {
  /// Cuando ya cargó, la barra termina de llenarse.
  final bool lista;

  const SplashView({super.key, this.lista = false});

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView> with TickerProviderStateMixin {
  // Entrada del logo y los textos
  late final AnimationController _entrada = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..forward();

  // Barra: avanza hasta casi el final y espera a que todo cargue
  late final AnimationController _barra = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..animateTo(0.88, curve: Curves.easeInOutCubic);

  @override
  void didUpdateWidget(SplashView old) {
    super.didUpdateWidget(old);
    if (widget.lista && !old.lista) {
      _barra.animateTo(1, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  @override
  void dispose() {
    _entrada.dispose();
    _barra.dispose();
    super.dispose();
  }

  Animation<double> _tramo(double desde, double hasta) =>
      CurvedAnimation(parent: _entrada, curve: Interval(desde, hasta, curve: Curves.easeOutCubic));

  @override
  Widget build(BuildContext context) {
    final logo = _tramo(0, 0.55);
    final textos = _tramo(0.3, 0.8);
    final pie = _tramo(0.55, 1);
    final alto = MediaQuery.sizeOf(context).height;

    return Material(
      color: AppColors.musgo,
      child: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.25),
            radius: 1.1,
            colors: [Color(0xFF3B5A46), AppColors.musgo, Color(0xFF29402F)],
            stops: [0, 0.55, 1],
          ),
        ),
        child: Stack(
          children: [
            // Trazo de hilo y cinta métrica, muy tenues
            const Positioned.fill(child: CustomPaint(painter: _Ornamento())),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(32, 0, 32, 28),
                child: Column(
                  children: [
                    const Spacer(flex: 5),
                    FadeTransition(
                      opacity: logo,
                      child: ScaleTransition(
                        scale: Tween(begin: 0.86, end: 1.0).animate(logo),
                        child: Image.asset(
                          LogoModistapp.crema,
                          height: (alto * 0.17).clamp(96, 150).toDouble(),
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),
                    const SizedBox(height: 26),
                    FadeTransition(
                      opacity: textos,
                      child: SlideTransition(
                        position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(textos),
                        child: const Column(
                          children: [
                            MarcaModistapp(sobreOscuro: true, tamano: 34),
                            SizedBox(height: 18),
                            _Separador(),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(flex: 6),
                    FadeTransition(
                      opacity: pie,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'ALTA COSTURA.\nA UN TOQUE DE TI.',
                            style: TextStyle(
                              fontFamily: AppFuentes.texto,
                              fontSize: 12,
                              height: 1.6,
                              letterSpacing: 2.2,
                              color: AppColors.marfil,
                            ),
                          ),
                          const SizedBox(height: 26),
                          const Text(
                            'CARGANDO...',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: AppFuentes.texto,
                              fontSize: 10.5,
                              letterSpacing: 3,
                              color: AppColors.eucalipto,
                            ),
                          ),
                          const SizedBox(height: 10),
                          AnimatedBuilder(
                            animation: _barra,
                            builder: (context, _) => _BarraCarga(progreso: _barra.value),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Línea fina con un rombo en el centro, debajo del nombre.
class _Separador extends StatelessWidget {
  const _Separador();

  @override
  Widget build(BuildContext context) {
    Widget linea() => Container(width: 38, height: 1, color: AppColors.eucalipto.withValues(alpha: 0.7));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        linea(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Transform.rotate(
            angle: math.pi / 4,
            child: Container(width: 5, height: 5, color: AppColors.eucalipto),
          ),
        ),
        linea(),
      ],
    );
  }
}

class _BarraCarga extends StatelessWidget {
  final double progreso;

  const _BarraCarga({required this.progreso});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 3,
      decoration: BoxDecoration(
        color: AppColors.marfil.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(2),
      ),
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: progreso.clamp(0.0, 1.0),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.marfil,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}

/// Dibujo de fondo: un hilo que cruza la pantalla y una cinta métrica en
/// la esquina, en trazo fino y casi transparente (como la hoja de MOYA).
class _Ornamento extends CustomPainter {
  const _Ornamento();

  @override
  void paint(Canvas canvas, Size size) {
    final trazo = Paint()
      ..color = AppColors.eucalipto.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;

    // Hilo ondulado de arriba a la derecha hacia abajo
    final w = size.width, h = size.height;
    final hilo = Path()
      ..moveTo(w * 1.05, h * 0.08)
      ..cubicTo(w * 0.55, h * 0.12, w * 0.95, h * 0.36, w * 0.62, h * 0.48)
      ..cubicTo(w * 0.35, h * 0.58, w * 0.9, h * 0.72, w * 0.72, h * 0.92);
    canvas.drawPath(hilo, trazo);

    // Cinta métrica curva en la esquina inferior derecha, con sus marcas
    final centro = Offset(w * 1.02, h * 0.78);
    final radio = w * 0.42;
    final cinta = Paint()
      ..color = AppColors.eucalipto.withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18;
    canvas.drawArc(Rect.fromCircle(center: centro, radius: radio), math.pi * 0.95, math.pi * 0.5, false, cinta);
    final marca = Paint()
      ..color = AppColors.eucalipto.withValues(alpha: 0.22)
      ..strokeWidth = 1;
    for (var i = 0; i <= 30; i++) {
      final a = math.pi * 0.95 + math.pi * 0.5 * i / 30;
      final largo = i % 5 == 0 ? 9.0 : 5.0;
      final exterior = centro + Offset(math.cos(a), math.sin(a)) * (radio + 9);
      final interior = centro + Offset(math.cos(a), math.sin(a)) * (radio + 9 - largo);
      canvas.drawLine(exterior, interior, marca);
    }
  }

  @override
  bool shouldRepaint(covariant _Ornamento oldDelegate) => false;
}
