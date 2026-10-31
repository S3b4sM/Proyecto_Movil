import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/app_colors.dart';
import '../../../core/catalogo_medidas.dart';
import '../../../core/medicion_corporal.dart';
import '../widgets/figura_medidas.dart';
import 'camara_soporte_stub.dart' if (dart.library.io) 'camara_soporte_movil.dart' as soporte;
import 'config_medicion.dart';

/// true en Android y iPhone, donde se puede medir con la cámara.
bool get camaraDisponible => soporte.camaraDisponible;

/// Abre la medición con cámara para [claves] (las que no se pueden medir
/// con cámara se ignoran). Devuelve las medidas que la persona aceptó, o
/// null si canceló.
Future<Map<String, MedidaEstimada>?> medirConCamara(
  BuildContext context, {
  required String genero,
  required List<String> claves,
  double? estaturaM,
}) {
  return Navigator.of(context).push<Map<String, MedidaEstimada>>(
    MaterialPageRoute(
      builder: (_) => MedicionIntroView(
        genero: genero,
        claves: [for (final c in claves) if (MedidasCamara.puedeMedir(c)) c],
        estaturaM: estaturaM,
      ),
    ),
  );
}

/// Antes de abrir la cámara: qué se va a medir, la estatura (para pasar
/// de píxeles a cm), el modo (solo o con ayuda) y consejos.
class MedicionIntroView extends StatefulWidget {
  final String genero;
  final List<String> claves;
  final double? estaturaM;

  const MedicionIntroView({super.key, required this.genero, required this.claves, this.estaturaM});

  @override
  State<MedicionIntroView> createState() => _MedicionIntroViewState();
}

class _MedicionIntroViewState extends State<MedicionIntroView> {
  late final _estatura = TextEditingController(text: widget.estaturaM?.toStringAsFixed(2) ?? '');
  final _formKey = GlobalKey<FormState>();
  bool _asistido = false;
  bool _voz = true;

  bool get _conLado => MedidasCamara.necesitaLado(widget.claves);

  @override
  void dispose() {
    _estatura.dispose();
    super.dispose();
  }

  Future<void> _empezar() async {
    if (!_formKey.currentState!.validate()) return;
    final estatura = double.parse(_estatura.text.trim().replaceAll(',', '.'));
    final config = ConfigMedicion(
      genero: widget.genero,
      claves: widget.claves,
      estaturaCm: estatura * 100,
      asistido: _asistido,
      voz: _voz,
      conLado: _conLado,
    );
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final medidas = await soporte.capturarMedidas(context, config);
    if (!mounted || medidas == null) return;
    if (medidas.isEmpty) {
      messenger.showSnackBar(const SnackBar(
        content: Text('No pude calcular las medidas. Intenta de nuevo con más luz y ropa ajustada.'),
      ));
      return;
    }
    final aceptadas = await navigator.push<Map<String, MedidaEstimada>>(
      MaterialPageRoute(
        builder: (_) => ResultadoMedicionView(genero: widget.genero, pedidas: widget.claves, medidas: medidas),
      ),
    );
    if (aceptadas != null && mounted) navigator.pop(aceptadas);
  }

  @override
  Widget build(BuildContext context) {
    final disponible = soporte.camaraDisponible;
    final etiquetas = [for (final c in widget.claves) MeasuresCatalog.etiqueta(c) ?? c];

    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        backgroundColor: AppColors.fondo,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.textoOscuro,
        title: const Text('Medir con la cámara', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      ),
      body: Form(
        key: _formKey,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.primaryGreen, AppColors.accentGreen],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 90,
                        height: 170,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: FiguraMedidas(
                              genero: widget.genero,
                              claves: widget.claves,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.claves.length == 1
                                  ? etiquetas.first
                                  : '${widget.claves.length} medidas',
                              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _conLado
                                  ? 'Te tomaré una foto de frente y otra de lado. Tarda menos de un minuto.'
                                  : 'Solo necesito verte de frente. Tarda unos segundos.',
                              style: const TextStyle(color: Colors.white70, height: 1.4),
                            ),
                            if (widget.claves.length > 1) ...[
                              const SizedBox(height: 8),
                              Text(
                                etiquetas.take(6).join(' · ') + (etiquetas.length > 6 ? ' y más' : ''),
                                style: const TextStyle(color: Colors.white, fontSize: 12),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (!disponible) ...[
                  const SizedBox(height: 16),
                  const _Nota(
                    icono: Icons.phone_iphone_rounded,
                    color: AppColors.info,
                    fondo: AppColors.infoLight,
                    texto: 'La medición con cámara funciona en la app de Android y iPhone. '
                        'Aquí puedes escribir tus medidas a mano.',
                  ),
                ],
                const SizedBox(height: 20),
                const _Titulo('Tu estatura'),
                const SizedBox(height: 4),
                const Text(
                  'Con ella paso de la imagen a centímetros. Mientras más exacta, mejores medidas.',
                  style: TextStyle(fontSize: 13, color: AppColors.textoGris),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _estatura,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  decoration: InputDecoration(
                    hintText: '1.65',
                    suffixText: 'm',
                    prefixIcon: const Icon(Icons.height_rounded),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  validator: (v) {
                    final n = double.tryParse(v?.trim().replaceAll(',', '.') ?? '');
                    if (n == null) return 'Escribe tu estatura en metros, por ejemplo 1.65';
                    if (n < 1 || n > 2.3) return 'Entre 1.00 y 2.30 m';
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                const _Titulo('¿Cómo te vas a medir?'),
                const SizedBox(height: 8),
                _OpcionModo(
                  icono: Icons.self_improvement_rounded,
                  titulo: 'Me mido solo',
                  texto: 'Apoya el celular de pie (en una mesa o contra un libro) y aléjate 2 a 3 pasos. '
                      'Te guío por voz.',
                  activo: !_asistido,
                  onTap: () => setState(() => _asistido = false),
                ),
                const SizedBox(height: 10),
                _OpcionModo(
                  icono: Icons.people_alt_rounded,
                  titulo: 'Me ayuda otra persona',
                  texto: 'Otra persona sostiene el celular a la altura de tu cintura con la cámara de atrás.',
                  activo: _asistido,
                  onTap: () => setState(() => _asistido = true),
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.borde),
                  ),
                  child: SwitchListTile(
                    value: _voz,
                    onChanged: (v) => setState(() => _voz = v),
                    activeTrackColor: AppColors.verde,
                    secondary: const Icon(Icons.record_voice_over_rounded, color: AppColors.verde),
                    title: const Text('Guía por voz', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('"Aléjate un poco… gira de lado… ¡listo!"'),
                  ),
                ),
                const SizedBox(height: 20),
                const _Titulo('Para que salga bien'),
                const SizedBox(height: 8),
                const _Consejo(Icons.checkroom_rounded, 'Ropa ajustada (leggins, camiseta) y sin zapatos.'),
                const _Consejo(Icons.wb_sunny_outlined, 'Buena luz y una pared despejada detrás.'),
                const _Consejo(Icons.accessibility_new_rounded, 'De frente: brazos un poco separados y pies separados.'),
                if (_conLado)
                  const _Consejo(Icons.rotate_right_rounded, 'De lado: brazos relajados, mirando al frente.'),
                const SizedBox(height: 16),
                const _Nota(
                  icono: Icons.lock_outline_rounded,
                  color: AppColors.success,
                  fondo: AppColors.successLight,
                  texto: 'Tus fotos no se guardan ni se envían: todo se calcula en tu celular '
                      'y solo se guardan los números.',
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: disponible && widget.claves.isNotEmpty ? _empezar : null,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.verde,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: const Icon(Icons.photo_camera_rounded),
            label: Text(
              disponible ? 'Empezar' : 'Disponible en la app del celular',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
        ),
      ),
    );
  }
}

/// Resultado: las medidas sobre la figura, con su confianza. La persona
/// elige cuáles usar (después puede ajustarlas a mano en la ficha).
class ResultadoMedicionView extends StatefulWidget {
  final String genero;
  final List<String> pedidas;
  final Map<String, MedidaEstimada> medidas;

  const ResultadoMedicionView({super.key, required this.genero, required this.pedidas, required this.medidas});

  @override
  State<ResultadoMedicionView> createState() => _ResultadoMedicionViewState();
}

class _ResultadoMedicionViewState extends State<ResultadoMedicionView> {
  late final List<String> _claves = [
    for (final m in MeasuresCatalog.campos(widget.genero))
      if (widget.medidas.containsKey(m.clave)) m.clave,
  ];
  late final Set<String> _elegidas = {..._claves};
  String? _seleccionada;

  @override
  Widget build(BuildContext context) {
    final faltantes = [
      for (final c in widget.pedidas)
        if (!widget.medidas.containsKey(c)) MeasuresCatalog.etiqueta(c) ?? c,
    ];

    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        backgroundColor: AppColors.fondo,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.textoOscuro,
        title: const Text('Tus medidas', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Container(
                height: 340,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.borde),
                ),
                child: FiguraMedidas(
                  genero: widget.genero,
                  claves: _claves,
                  seleccionada: _seleccionada,
                  valores: {for (final c in _claves) c: '${widget.medidas[c]!.texto} cm'},
                  onSeleccionar: (c) => setState(() => _seleccionada = c),
                ),
              ),
              const SizedBox(height: 12),
              const _LeyendaConfianza(),
              const SizedBox(height: 12),
              for (final clave in _claves)
                _FilaResultado(
                  medida: widget.medidas[clave]!,
                  elegida: _elegidas.contains(clave),
                  seleccionada: _seleccionada == clave,
                  onElegir: (v) => setState(() => v ? _elegidas.add(clave) : _elegidas.remove(clave)),
                  onTap: () => setState(() => _seleccionada = clave),
                ),
              if (faltantes.isNotEmpty) ...[
                const SizedBox(height: 8),
                _Nota(
                  icono: Icons.edit_outlined,
                  color: AppColors.warning,
                  fondo: AppColors.warningLight,
                  texto: 'No pude medir: ${faltantes.join(', ')}. Puedes escribirlas a mano.',
                ),
              ],
              const SizedBox(height: 8),
              const Text(
                'Son medidas sugeridas por la cámara: revísalas y ajústalas si hace falta. '
                'Tu taller verá cuáles se tomaron con cámara.',
                style: TextStyle(fontSize: 12, color: AppColors.textoGris, height: 1.4),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.verde,
                    minimumSize: const Size.fromHeight(52),
                    side: const BorderSide(color: AppColors.verde),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('Repetir'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: _elegidas.isEmpty
                      ? null
                      : () => Navigator.of(context).pop({
                            for (final c in _elegidas) c: widget.medidas[c]!,
                          }),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.verde,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(
                    'Usar ${_elegidas.length} ${_elegidas.length == 1 ? 'medida' : 'medidas'}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Color y texto de la confianza de una medida de cámara.
(Color, Color, String) estiloConfianza(Confianza c) => switch (c) {
      Confianza.alta => (AppColors.success, AppColors.successLight, 'Confiable'),
      Confianza.media => (AppColors.warning, AppColors.warningLight, 'Estimada'),
      Confianza.baja => (AppColors.danger, AppColors.dangerLight, 'Aproximada'),
    };

class _FilaResultado extends StatelessWidget {
  final MedidaEstimada medida;
  final bool elegida;
  final bool seleccionada;
  final ValueChanged<bool> onElegir;
  final VoidCallback onTap;

  const _FilaResultado({
    required this.medida,
    required this.elegida,
    required this.seleccionada,
    required this.onElegir,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final (color, fondo, texto) = estiloConfianza(medida.confianza);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: seleccionada ? AppColors.gold : AppColors.borde, width: seleccionada ? 1.6 : 1),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: seleccionada ? AppColors.gold.withValues(alpha: 0.2) : AppColors.infoLight,
                  child: Icon(
                    Icons.straighten_rounded,
                    size: 15,
                    color: seleccionada ? AppColors.goldDark : AppColors.info,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        MeasuresCatalog.etiqueta(medida.clave) ?? medida.clave,
                        style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textoOscuro),
                      ),
                      const SizedBox(height: 2),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(8)),
                        child: Text(texto, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${medida.texto} cm',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.textoOscuro),
                ),
                Checkbox(
                  value: elegida,
                  activeColor: AppColors.verde,
                  onChanged: (v) => onElegir(v ?? false),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LeyendaConfianza extends StatelessWidget {
  const _LeyendaConfianza();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: [
        for (final c in Confianza.values)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: estiloConfianza(c).$1, shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Text(
                switch (c) {
                  Confianza.alta => 'Confiable (±2 cm)',
                  Confianza.media => 'Estimada (±4 cm)',
                  Confianza.baja => 'Aproximada: revísala',
                },
                style: const TextStyle(fontSize: 12, color: AppColors.textoGris),
              ),
            ],
          ),
      ],
    );
  }
}

class _Titulo extends StatelessWidget {
  final String texto;
  const _Titulo(this.texto);

  @override
  Widget build(BuildContext context) => Text(
        texto,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textoOscuro),
      );
}

class _OpcionModo extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String texto;
  final bool activo;
  final VoidCallback onTap;

  const _OpcionModo({
    required this.icono,
    required this.titulo,
    required this.texto,
    required this.activo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: activo ? AppColors.verdeSuave : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: activo ? AppColors.verde : AppColors.borde, width: activo ? 1.6 : 1),
          ),
          child: Row(
            children: [
              Icon(icono, color: activo ? AppColors.verde : AppColors.textoGris, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titulo, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textoOscuro)),
                    const SizedBox(height: 2),
                    Text(texto, style: const TextStyle(fontSize: 13, color: AppColors.textoGris, height: 1.3)),
                  ],
                ),
              ),
              Icon(
                activo ? Icons.radio_button_checked : Icons.radio_button_off,
                color: activo ? AppColors.verde : AppColors.textoGris,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Consejo extends StatelessWidget {
  final IconData icono;
  final String texto;
  const _Consejo(this.icono, this.texto);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icono, size: 20, color: AppColors.goldDark),
          const SizedBox(width: 10),
          Expanded(child: Text(texto, style: const TextStyle(color: AppColors.textoOscuro))),
        ],
      ),
    );
  }
}

class _Nota extends StatelessWidget {
  final IconData icono;
  final Color color;
  final Color fondo;
  final String texto;

  const _Nota({required this.icono, required this.color, required this.fondo, required this.texto});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(14)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(texto, style: TextStyle(color: color, fontSize: 13, height: 1.4))),
        ],
      ),
    );
  }
}
