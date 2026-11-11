import 'dart:async';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:google_mlkit_selfie_segmentation/google_mlkit_selfie_segmentation.dart';
import '../../../core/app_colors.dart';
import '../../../core/medicion_corporal.dart';
import 'config_medicion.dart';

enum _Paso { frente, lado, calculando }

/// Toma guiada con la cámara: la persona se ubica de pies a cabeza, la
/// app le indica (en pantalla y por voz) cómo acomodarse y, cuando está
/// quieta, cuenta 3-2-1 y analiza varias tomas seguidas. Si hacen falta
/// contornos, repite de lado. Las imágenes no se guardan: solo los números.
class CamaraMedicionView extends StatefulWidget {
  final ConfigMedicion config;

  const CamaraMedicionView({super.key, required this.config});

  @override
  State<CamaraMedicionView> createState() => _CamaraMedicionViewState();
}

class _CamaraMedicionViewState extends State<CamaraMedicionView> {
  static const _tomasPorPaso = 6;
  static const _cuadrosQuieto = 6;

  final _detector = PoseDetector(
    options: PoseDetectorOptions(mode: PoseDetectionMode.stream, model: PoseDetectionModel.accurate),
  );
  final _segmentador = SelfieSegmenter(mode: SegmenterMode.stream);
  final _voz = FlutterTts();

  List<CameraDescription> _camaras = [];
  CameraController? _camara;
  String? _error;

  _Paso _paso = _Paso.frente;
  Indicacion _indicacion = Indicacion.sinPersona;
  PoseCuerpo? _pose;
  PoseCuerpo? _poseAnterior;
  int _quieto = 0;
  int? _cuenta;
  Timer? _temporizador;
  bool _capturando = false;
  bool _ocupado = false;
  late bool _vozActiva = widget.config.voz;
  final List<AnalisisToma> _frente = [];
  final List<AnalisisToma> _lado = [];

  String? _ultimoDicho;
  DateTime _ultimaVez = DateTime(2000);

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _prepararVoz();
    _iniciarCamara(trasera: widget.config.asistido);
  }

  @override
  void dispose() {
    _temporizador?.cancel();
    final camara = _camara;
    _camara = null;
    if (camara != null) {
      if (camara.value.isStreamingImages) camara.stopImageStream().catchError((_) {});
      camara.dispose();
    }
    _detector.close();
    _segmentador.close();
    _voz.stop();
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  Future<void> _prepararVoz() async {
    try {
      await _voz.setLanguage('es-ES');
      await _voz.setSpeechRate(Platform.isIOS ? 0.5 : 0.55);
    } catch (_) {
      // Sin voz en español se sigue con los textos en pantalla
    }
  }

  /// Habla, sin repetir la misma frase seguida (salvo cada 6 s).
  void _decir(String texto, {bool siempre = false}) {
    if (!_vozActiva) return;
    final ahora = DateTime.now();
    if (!siempre && texto == _ultimoDicho && ahora.difference(_ultimaVez).inSeconds < 6) return;
    if (!siempre && ahora.difference(_ultimaVez).inMilliseconds < 2500) return;
    _ultimoDicho = texto;
    _ultimaVez = ahora;
    _voz.stop().then((_) => _voz.speak(texto));
  }

  Future<void> _iniciarCamara({required bool trasera}) async {
    try {
      if (_camaras.isEmpty) _camaras = await availableCameras();
      if (_camaras.isEmpty) throw CameraException('SinCamara', 'Este celular no tiene cámara.');
      final buscada = trasera ? CameraLensDirection.back : CameraLensDirection.front;
      final descripcion = _camaras.firstWhere((c) => c.lensDirection == buscada, orElse: () => _camaras.first);

      final anterior = _camara;
      _camara = null;
      if (anterior != null) {
        if (anterior.value.isStreamingImages) await anterior.stopImageStream();
        await anterior.dispose();
      }

      final camara = CameraController(
        descripcion,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
      );
      await camara.initialize();
      if (!mounted) {
        await camara.dispose();
        return;
      }
      await camara.startImageStream(_procesar);
      setState(() {
        _camara = camara;
        _error = null;
      });
      _decir(widget.config.asistido
          ? 'Apunta la cámara a la persona, de pies a cabeza'
          : 'Apoya el celular y aléjate hasta que se vea todo tu cuerpo');
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() => _error = switch (e.code) {
            'CameraAccessDenied' || 'CameraAccessDeniedWithoutPrompt' || 'CameraAccessRestricted' =>
              'Necesitamos permiso para usar la cámara. Actívalo en los ajustes del celular.',
            _ => 'No se pudo abrir la cámara: ${e.description ?? e.code}',
          });
    }
  }

  // ------------------------------------------------------------------
  // Análisis de cada cuadro de la cámara
  // ------------------------------------------------------------------

  Future<void> _procesar(CameraImage imagen) async {
    final camara = _camara;
    if (_ocupado || camara == null || _paso == _Paso.calculando) return;
    _ocupado = true;
    try {
      final entrada = _entradaDe(imagen, camara);
      if (entrada == null) return;
      final (input, tamano) = entrada;
      final poses = await _detector.processImage(input);
      if (!mounted) return;
      final pose = poses.isEmpty ? null : _poseCuerpo(poses.first, tamano);

      var indicacion = Medicion.revisarEncuadre(pose, lado: _paso == _Paso.lado);
      if (_brillo(imagen) < 45) indicacion = Indicacion.faltaLuz;

      // Quieto varios cuadros seguidos y bien ubicado: empieza la cuenta
      if (indicacion == Indicacion.listo && pose != null) {
        final previa = _poseAnterior;
        _quieto = previa != null && Medicion.estaQuieto(previa, pose) ? _quieto + 1 : 0;
        if (_quieto < _cuadrosQuieto && _cuenta == null && !_capturando) indicacion = Indicacion.quieto;
      } else {
        _quieto = 0;
        if (_cuenta != null) _cancelarCuenta();
      }
      _poseAnterior = pose;

      if (_capturando && indicacion == Indicacion.listo && pose != null) {
        await _tomar(input, pose);
      } else if (_quieto >= _cuadrosQuieto && _cuenta == null && !_capturando) {
        _empezarCuenta();
      }

      if (!mounted) return;
      setState(() {
        _pose = pose;
        _indicacion = indicacion;
      });
      if (indicacion != Indicacion.listo && !_capturando) _decir(indicacion.texto);
    } catch (e) {
      debugPrint('Medición: $e');
    } finally {
      _ocupado = false;
    }
  }

  Future<void> _tomar(InputImage input, PoseCuerpo pose) async {
    MascaraCuerpo? mascara;
    final m = await _segmentador.processImage(input);
    // La máscara debe estar en la misma orientación que la pose
    if (m != null && (m.width > m.height) == (pose.ancho > pose.alto)) {
      mascara = MascaraCuerpo(m.width, m.height, m.confidences);
    }
    final lado = _paso == _Paso.lado;
    final toma = Medicion.analizar(
      pose,
      mascara,
      estaturaCm: widget.config.estaturaCm,
      lado: lado,
      alturasFrente: lado ? _alturasFrente() : const {},
    );
    if (toma == null) return;
    (lado ? _lado : _frente).add(toma);
    if ((lado ? _lado : _frente).length >= _tomasPorPaso) _terminarPaso();
  }

  /// Alturas de los contornos de frente (la mediana de las tomas).
  Map<String, double> _alturasFrente() {
    final alturas = <String, List<double>>{};
    for (final t in _frente) {
      t.alturas.forEach((k, v) => alturas.putIfAbsent(k, () => []).add(v));
    }
    return alturas.map((k, v) => MapEntry(k, (v..sort())[v.length ~/ 2]));
  }

  void _empezarCuenta() {
    setState(() => _cuenta = 3);
    _decir('3', siempre: true);
    _temporizador = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      final siguiente = (_cuenta ?? 1) - 1;
      if (siguiente <= 0) {
        t.cancel();
        setState(() {
          _cuenta = null;
          _capturando = true;
        });
        _decir('Midiendo, no te muevas', siempre: true);
      } else {
        setState(() => _cuenta = siguiente);
        _decir('$siguiente', siempre: true);
      }
    });
  }

  void _cancelarCuenta() {
    _temporizador?.cancel();
    _temporizador = null;
    _cuenta = null;
  }

  void _terminarPaso() {
    _capturando = false;
    _quieto = 0;
    HapticFeedback.mediumImpact();
    if (_paso == _Paso.frente && widget.config.conLado) {
      setState(() => _paso = _Paso.lado);
      _decir('¡Bien! Ahora gira de lado, como de perfil', siempre: true);
      return;
    }
    setState(() => _paso = _Paso.calculando);
    _decir('¡Listo! Ya tengo tus medidas', siempre: true);
    final resultado = Medicion.combinar(genero: widget.config.genero, frente: _frente, lado: _lado)
      ..removeWhere((clave, _) => !widget.config.claves.contains(clave));
    Navigator.of(context).pop(resultado);
  }

  void _reiniciar() {
    _cancelarCuenta();
    setState(() {
      _frente.clear();
      _lado.clear();
      _capturando = false;
      _quieto = 0;
      _paso = _Paso.frente;
    });
  }

  // ------------------------------------------------------------------
  // Conversión de la imagen de la cámara para ML Kit
  // ------------------------------------------------------------------

  static const _orientaciones = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  /// La imagen para ML Kit y su tamaño ya enderezada (como se ve la persona).
  (InputImage, Size)? _entradaDe(CameraImage imagen, CameraController camara) {
    final sensor = camara.description.sensorOrientation;
    InputImageRotation? rotacion;
    if (Platform.isIOS) {
      rotacion = InputImageRotationValue.fromRawValue(sensor);
    } else {
      var compensacion = _orientaciones[camara.value.deviceOrientation];
      if (compensacion == null) return null;
      compensacion = camara.description.lensDirection == CameraLensDirection.front
          ? (sensor + compensacion) % 360
          : (sensor - compensacion + 360) % 360;
      rotacion = InputImageRotationValue.fromRawValue(compensacion);
    }
    if (rotacion == null) return null;

    final formato = InputImageFormatValue.fromRawValue(imagen.format.raw);
    if (formato == null ||
        (Platform.isAndroid && formato != InputImageFormat.nv21) ||
        (Platform.isIOS && formato != InputImageFormat.bgra8888) ||
        imagen.planes.length != 1) {
      return null;
    }
    final plano = imagen.planes.first;
    final tamano = Size(imagen.width.toDouble(), imagen.height.toDouble());
    // La pantalla está fija en vertical: los puntos vienen en la imagen
    // vertical. En Android el cuadro llega acostado; en iPhone ya vertical.
    final girada = tamano.width > tamano.height;
    return (
      InputImage.fromBytes(
        bytes: plano.bytes,
        metadata: InputImageMetadata(
          size: tamano,
          rotation: rotacion,
          format: formato,
          bytesPerRow: plano.bytesPerRow,
        ),
      ),
      girada ? tamano.flipped : tamano,
    );
  }

  /// Brillo promedio (0 a 255), muestreando la imagen.
  static double _brillo(CameraImage imagen) {
    final bytes = imagen.planes.first.bytes;
    final bgra = imagen.format.group == ImageFormatGroup.bgra8888;
    // En nv21 los primeros ancho x alto bytes son la luminosidad
    final limite = bgra ? bytes.length : imagen.width * imagen.height;
    final paso = bgra ? 4 * 151 : 149;
    var suma = 0, n = 0;
    for (var i = 0; i + 2 < limite && i + 2 < bytes.length; i += paso) {
      suma += bgra ? (bytes[i] + bytes[i + 1] + bytes[i + 2]) ~/ 3 : bytes[i];
      n++;
    }
    return n == 0 ? 255 : suma / n;
  }

  static const _tipos = {
    Punto.nariz: PoseLandmarkType.nose,
    Punto.ojoIzq: PoseLandmarkType.leftEye,
    Punto.ojoDer: PoseLandmarkType.rightEye,
    Punto.hombroIzq: PoseLandmarkType.leftShoulder,
    Punto.hombroDer: PoseLandmarkType.rightShoulder,
    Punto.codoIzq: PoseLandmarkType.leftElbow,
    Punto.codoDer: PoseLandmarkType.rightElbow,
    Punto.munecaIzq: PoseLandmarkType.leftWrist,
    Punto.munecaDer: PoseLandmarkType.rightWrist,
    Punto.caderaIzq: PoseLandmarkType.leftHip,
    Punto.caderaDer: PoseLandmarkType.rightHip,
    Punto.rodillaIzq: PoseLandmarkType.leftKnee,
    Punto.rodillaDer: PoseLandmarkType.rightKnee,
    Punto.tobilloIzq: PoseLandmarkType.leftAnkle,
    Punto.tobilloDer: PoseLandmarkType.rightAnkle,
    Punto.talonIzq: PoseLandmarkType.leftHeel,
    Punto.talonDer: PoseLandmarkType.rightHeel,
    Punto.pieIzq: PoseLandmarkType.leftFootIndex,
    Punto.pieDer: PoseLandmarkType.rightFootIndex,
  };

  static PoseCuerpo _poseCuerpo(Pose pose, Size tamano) => PoseCuerpo(
        {
          for (final MapEntry(key: punto, value: tipo) in _tipos.entries)
            if (pose.landmarks[tipo] case final l?) punto: PuntoPose(l.x, l.y, l.likelihood),
        },
        ancho: tamano.width,
        alto: tamano.height,
      );

  // ------------------------------------------------------------------
  // Pantalla
  // ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final camara = _camara;
    return Scaffold(
      backgroundColor: Colors.black,
      body: _error != null
          ? _ErrorCamara(mensaje: _error!, onReintentar: () => _iniciarCamara(trasera: widget.config.asistido))
          : camara == null || !camara.value.isInitialized
              ? const Center(child: CircularProgressIndicator(color: Colors.white))
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    _Vista(camara: camara, pose: _pose, lado: _paso == _Paso.lado, listo: _indicacion == Indicacion.listo),
                    SafeArea(child: _controles(camara)),
                  ],
                ),
    );
  }

  Widget _controles(CameraController camara) {
    final pasos = widget.config.conLado ? 2 : 1;
    final numeroPaso = _paso == _Paso.frente ? 1 : 2;
    final progreso = (_paso == _Paso.lado ? _lado : _frente).length / _tomasPorPaso;
    final frontal = camara.description.lensDirection == CameraLensDirection.front;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Row(
            children: [
              _BotonRedondo(icono: Icons.close, onTap: () => Navigator.of(context).pop()),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _paso == _Paso.calculando
                        ? 'Calculando...'
                        : 'Paso $numeroPaso de $pasos · ${_paso == _Paso.lado ? 'De lado' : 'De frente'}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _BotonRedondo(
                icono: _vozActiva ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                onTap: () {
                  setState(() => _vozActiva = !_vozActiva);
                  if (!_vozActiva) _voz.stop();
                },
              ),
              const SizedBox(width: 8),
              _BotonRedondo(
                icono: Icons.cameraswitch_rounded,
                onTap: () {
                  _reiniciar();
                  _iniciarCamara(trasera: frontal);
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: Center(
            child: _cuenta == null
                ? null
                : Text(
                    '$_cuenta',
                    style: const TextStyle(
                      fontSize: 120,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      shadows: [Shadow(blurRadius: 24, color: Colors.black54)],
                    ),
                  ),
          ),
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    _capturando
                        ? Icons.straighten_rounded
                        : _indicacion == Indicacion.listo || _indicacion == Indicacion.quieto
                            ? Icons.check_circle_rounded
                            : Icons.info_outline_rounded,
                    color: _indicacion == Indicacion.listo || _indicacion == Indicacion.quieto
                        ? AppColors.success
                        : AppColors.warning,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _capturando
                          ? 'Midiendo... no te muevas'
                          : _cuenta != null
                              ? '¡Quieto! Tomando la medida en $_cuenta'
                              : _indicacion == Indicacion.listo
                                  ? 'Perfecto, quédate así'
                                  : _indicacion.texto,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textoOscuro,
                      ),
                    ),
                  ),
                ],
              ),
              if (_capturando) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progreso,
                    minHeight: 6,
                    color: AppColors.verde,
                    backgroundColor: AppColors.verdeSuave,
                  ),
                ),
              ] else ...[
                const SizedBox(height: 6),
                Text(
                  _paso == _Paso.lado
                      ? 'Brazos relajados a los lados, mirando al frente.'
                      : 'Ropa ajustada, brazos un poco separados y pies separados.',
                  style: const TextStyle(fontSize: 13, color: AppColors.textoGris),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// La imagen de la cámara con la silueta guía y el esqueleto detectado.
class _Vista extends StatelessWidget {
  final CameraController camara;
  final PoseCuerpo? pose;
  final bool lado;
  final bool listo;

  const _Vista({required this.camara, required this.pose, required this.lado, required this.listo});

  @override
  Widget build(BuildContext context) {
    // Tamaño de la imagen enderezada (vertical)
    final tamano = camara.value.previewSize!;
    final ancho = tamano.shortestSide, alto = tamano.longestSide;
    final espejo = camara.description.lensDirection == CameraLensDirection.front;
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: ancho,
          height: alto,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CameraPreview(camara),
              CustomPaint(
                painter: _PintorEsqueleto(pose: pose, espejo: espejo, lado: lado, listo: listo),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PintorEsqueleto extends CustomPainter {
  final PoseCuerpo? pose;
  final bool espejo;
  final bool lado;
  final bool listo;

  _PintorEsqueleto({required this.pose, required this.espejo, required this.lado, required this.listo});

  static const _huesos = [
    (Punto.hombroIzq, Punto.hombroDer),
    (Punto.hombroIzq, Punto.codoIzq),
    (Punto.codoIzq, Punto.munecaIzq),
    (Punto.hombroDer, Punto.codoDer),
    (Punto.codoDer, Punto.munecaDer),
    (Punto.hombroIzq, Punto.caderaIzq),
    (Punto.hombroDer, Punto.caderaDer),
    (Punto.caderaIzq, Punto.caderaDer),
    (Punto.caderaIzq, Punto.rodillaIzq),
    (Punto.rodillaIzq, Punto.tobilloIzq),
    (Punto.caderaDer, Punto.rodillaDer),
    (Punto.rodillaDer, Punto.tobilloDer),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // Zona guía donde ubicarse
    final guia = RRect.fromRectAndRadius(
      Rect.fromLTRB(size.width * (lado ? 0.32 : 0.2), size.height * 0.04, size.width * (lado ? 0.68 : 0.8),
          size.height * 0.96),
      Radius.circular(size.width * 0.12),
    );
    final colorGuia = listo ? const Color(0xFFA8D5A2) : Colors.white;
    final pincelGuia = Paint()
      ..color = colorGuia.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.008;
    final camino = Path()..addRRect(guia);
    for (final m in camino.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += size.width * 0.05) {
        canvas.drawPath(m.extractPath(d, d + size.width * 0.03), pincelGuia);
      }
    }

    final p = pose;
    if (p == null) return;
    final escalaX = size.width / p.ancho, escalaY = size.height / p.alto;
    Offset? en(Punto punto) {
      final pp = p[punto];
      if (pp == null) return null;
      final x = pp.x * escalaX;
      return Offset(espejo ? size.width - x : x, pp.y * escalaY);
    }

    final hueso = Paint()
      ..color = (listo ? const Color(0xFFA8D5A2) : AppColors.gold).withValues(alpha: 0.9)
      ..strokeWidth = size.width * 0.012
      ..strokeCap = StrokeCap.round;
    for (final (a, b) in _huesos) {
      final pa = en(a), pb = en(b);
      if (pa != null && pb != null) canvas.drawLine(pa, pb, hueso);
    }
    final articulacion = Paint()..color = Colors.white;
    for (final punto in Punto.values) {
      final o = en(punto);
      if (o != null) canvas.drawCircle(o, size.width * 0.012, articulacion);
    }
  }

  @override
  bool shouldRepaint(_PintorEsqueleto old) =>
      old.pose != pose || old.listo != listo || old.lado != lado || old.espejo != espejo;
}

class _BotonRedondo extends StatelessWidget {
  final IconData icono;
  final VoidCallback onTap;

  const _BotonRedondo({required this.icono, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black54,
      shape: const CircleBorder(),
      child: IconButton(onPressed: onTap, icon: Icon(icono, color: Colors.white)),
    );
  }
}

class _ErrorCamara extends StatelessWidget {
  final String mensaje;
  final VoidCallback onReintentar;

  const _ErrorCamara({required this.mensaje, required this.onReintentar});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.no_photography_outlined, color: Colors.white, size: 56),
            const SizedBox(height: 16),
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 16),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: onReintentar,
              style: FilledButton.styleFrom(backgroundColor: AppColors.verde),
              child: const Text('Reintentar'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Volver', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}
