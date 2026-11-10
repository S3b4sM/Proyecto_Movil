import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../controllers/medidas_controller.dart';
import '../../core/app_colors.dart';
import '../../core/catalogo_medidas.dart';
import '../../core/medicion_corporal.dart';
import '../../models/ficha_medidas.dart';
import '../../shared/widgets/formulario_widgets.dart';
import 'camara/medicion_camara.dart';
import 'widgets/figura_medidas.dart';
import 'widgets/panel_figura.dart';

/// Abre el formulario de una ficha (nueva o [existente]). Devuelve true
/// si se guardó. [pedidas] son medidas que pidió el taller por el chat.
Future<bool?> abrirFormularioFicha(
  BuildContext context,
  MedidasController controller, {
  FichaMedidas? existente,
  List<String> pedidas = const [],
}) {
  return Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (_) => FichaMedidasFormView(
        controller: controller,
        existente: existente,
        pedidas: pedidas,
      ),
    ),
  );
}

/// Formulario de una ficha de medidas de dama o caballero. Ninguna medida
/// es obligatoria: se guarda lo que se haya llenado. Se puede llenar en la
/// figura (tocando cada línea), en la lista o con la cámara.
class FichaMedidasFormView extends StatefulWidget {
  final MedidasController controller;
  final FichaMedidas? existente;
  final List<String> pedidas;

  const FichaMedidasFormView({
    super.key,
    required this.controller,
    this.existente,
    this.pedidas = const [],
  });

  @override
  State<FichaMedidasFormView> createState() => _FichaMedidasFormViewState();
}

class _FichaMedidasFormViewState extends State<FichaMedidasFormView> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _notasCtrl;

  /// Un campo por cada clave de ambos catálogos: al cambiar de género se
  /// conservan las medidas comunes (cintura, cadera...).
  final Map<String, TextEditingController> _campos = {};

  late String _genero;
  bool _cambios = false;
  bool _verFigura = true;

  /// Medidas tomadas con la cámara y el valor que puso la cámara: si la
  /// persona lo cambia a mano, deja de contar como medida de cámara.
  late final Map<String, SelloCamara> _camara = {...?widget.existente?.camara};
  late final Map<String, String> _valoresCamara = {
    for (final c in _camara.keys) c: widget.existente!.datos[c] ?? '',
  };

  bool get _editando => widget.existente != null;

  @override
  void initState() {
    super.initState();
    final f = widget.existente;
    _genero = f?.genero ?? _generoPedido() ?? MeasuresCatalog.dama;
    _nombreCtrl = TextEditingController(
      text: f?.nombre ?? (widget.controller.esVistaTaller ? 'Medidas del taller' : 'Mis medidas'),
    );
    _notasCtrl = TextEditingController(text: f?.notas ?? '');
    for (final m in [
      ...MeasuresCatalog.campos(MeasuresCatalog.dama),
      ...MeasuresCatalog.campos(MeasuresCatalog.caballero),
    ]) {
      _campos.putIfAbsent(m.clave, () {
        final campo = TextEditingController(text: f?.datos[m.clave] ?? '');
        return campo
          ..addListener(() {
            _marcarCambio();
            if (_camara.containsKey(m.clave) && campo.text.trim() != _valoresCamara[m.clave]) {
              _camara.remove(m.clave);
            }
          });
      });
    }
    _nombreCtrl.addListener(_marcarCambio);
    _notasCtrl.addListener(_marcarCambio);
  }

  /// Género del catálogo que tiene las medidas que pidió el taller.
  String? _generoPedido() {
    if (widget.pedidas.isEmpty) return null;
    final claves = MeasuresCatalog.campos(MeasuresCatalog.caballero).map((m) => m.clave).toSet();
    return widget.pedidas.every(claves.contains) ? MeasuresCatalog.caballero : MeasuresCatalog.dama;
  }

  /// Abre la cámara para [claves] y llena los campos con lo que se acepte.
  Future<void> _medirConCamara(List<String> claves) async {
    final messenger = ScaffoldMessenger.of(context);
    final estatura = double.tryParse(_campos['estatura']!.text.trim().replaceAll(',', '.'));
    final medidas = await medirConCamara(context, genero: _genero, claves: claves, estaturaM: estatura);
    if (medidas == null || !mounted) return;
    final hoy = DateTime.now();
    setState(() {
      for (final MapEntry(key: clave, value: medida) in medidas.entries) {
        _valoresCamara[clave] = medida.texto;
        _camara[clave] = SelloCamara(medida.confianza, hoy);
        _campos[clave]!.text = medida.texto;
      }
    });
    messenger.showSnackBar(SnackBar(
      content: Text(
        medidas.length == 1
            ? '${MeasuresCatalog.etiqueta(medidas.keys.first)} lista. Revisa y guarda la ficha.'
            : 'Se llenaron ${medidas.length} medidas con la cámara. Revisa y guarda la ficha.',
      ),
      backgroundColor: AppColors.verde,
    ));
  }

  /// Hoja para escribir una medida (o medirla con la cámara).
  Future<void> _editarMedida(String clave) async {
    final medida = MeasuresCatalog.campos(_genero).firstWhere((m) => m.clave == clave);
    final formulario = GlobalKey<FormState>();
    final usarCamara = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        void listo() {
          if (formulario.currentState!.validate()) Navigator.pop(ctx);
        }

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Form(
            key: formulario,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: AppColors.borde, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  medida.etiqueta,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textoOscuro),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 190,
                  child: AnimacionMedida(genero: _genero, clave: clave),
                ),
                const SizedBox(height: 16),
                _CampoMedida(
                  clave: clave,
                  campos: _campos,
                  onCambio: () {},
                  onListo: listo,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (MedidasCamara.puedeMedir(clave)) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.pop(ctx, true),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.verde,
                            side: const BorderSide(color: AppColors.verde),
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: const Icon(Icons.photo_camera_rounded),
                          label: const Text('Con cámara'),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: FilledButton(
                        onPressed: listo,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.verde,
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Listo', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted) return;
    setState(() {});
    if (usarCamara == true) await _medirConCamara([clave]);
  }

  /// Animación de cómo tomarse una medida (vista de lista).
  void _comoMedir(MedidaDef medida) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: AppColors.borde, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                medida.etiqueta,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textoOscuro),
              ),
              const SizedBox(height: 12),
              SizedBox(height: 230, child: AnimacionMedida(genero: _genero, clave: medida.clave)),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.verde,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Entendido', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _notasCtrl.dispose();
    for (final c in _campos.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _marcarCambio() {
    if (!_cambios) setState(() => _cambios = true);
  }

  int get _llenas => MeasuresCatalog.campos(_genero)
      .where((m) => _campos[m.clave]!.text.trim().isNotEmpty)
      .length;

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Revisa los valores marcados en rojo.')),
      );
      return;
    }
    // Solo las medidas del género elegido
    final datos = {
      for (final m in MeasuresCatalog.campos(_genero))
        m.clave: _campos[m.clave]!.text,
    };
    final error = await widget.controller.guardar(
      existente: widget.existente,
      nombre: _nombreCtrl.text,
      genero: _genero,
      datos: datos,
      camara: {
        for (final MapEntry(:key, :value) in _camara.entries)
          if (datos.containsKey(key)) key: value,
      },
      notas: _notasCtrl.text,
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: AppColors.error),
      );
    }
  }

  Future<bool> _confirmarSalida() async {
    if (!_cambios) return true;
    final salir = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Salir sin guardar?'),
        content: const Text('Perderás las medidas que escribiste.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Seguir editando'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Salir'),
          ),
        ],
      ),
    );
    return salir == true;
  }

  @override
  Widget build(BuildContext context) {
    final total = MeasuresCatalog.campos(_genero).length;

    return PopScope(
      canPop: !_cambios,
      onPopInvokedWithResult: (salio, _) async {
        if (salio) return;
        final navigator = Navigator.of(context);
        if (await _confirmarSalida()) navigator.pop(false);
      },
      child: Scaffold(
        backgroundColor: AppColors.fondo,
        appBar: AppBar(
          backgroundColor: AppColors.fondo,
          surfaceTintColor: Colors.transparent,
          foregroundColor: AppColors.textoOscuro,
          title: Text(
            _editando ? 'Editar medidas' : 'Nueva ficha de medidas',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
        ),
        body: Form(
          key: _formKey,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  TextFormField(
                    controller: _nombreCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: decoracionCampo(
                      'Nombre de la ficha',
                      Icons.label_outline,
                    ).copyWith(hintText: 'Ej: Mis medidas, Traje de boda'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Ponle un nombre a la ficha'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  _SelectorGenero(
                    genero: _genero,
                    onCambio: (g) => setState(() {
                      _genero = g;
                      _cambios = true;
                    }),
                  ),
                  if (widget.pedidas.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _AvisoPedidas(
                      pedidas: widget.pedidas,
                      onCamara: widget.pedidas.any(MedidasCamara.puedeMedir)
                          ? () => _medirConCamara(widget.pedidas)
                          : null,
                    ),
                  ],
                  const SizedBox(height: 16),
                  _Progreso(
                    llenas: _llenas,
                    total: total,
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, icon: Icon(Icons.accessibility_new_rounded), label: Text('Figura')),
                      ButtonSegment(value: false, icon: Icon(Icons.view_list_rounded), label: Text('Lista')),
                    ],
                    selected: {_verFigura},
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      selectedBackgroundColor: AppColors.verde,
                      selectedForegroundColor: Colors.white,
                      backgroundColor: Colors.white,
                    ),
                    onSelectionChanged: (s) => setState(() => _verFigura = s.first),
                  ),
                  const SizedBox(height: 16),
                  if (_verFigura) ...[
                    PanelFiguraMedidas(
                      genero: _genero,
                      campos: _campos,
                      camara: _camara.keys.toSet(),
                      pedidas: widget.pedidas,
                      onEditar: _editarMedida,
                      onCamara: _medirConCamara,
                    ),
                    const SizedBox(height: 8),
                  ] else
                    for (final seccion in MeasuresCatalog.secciones(_genero)) ...[
                      _Seccion(
                        seccion: seccion,
                        campos: _campos,
                        camara: _camara.keys.toSet(),
                        onComoMedir: _comoMedir,
                        onCambio: () => setState(() {}),
                      ),
                      const SizedBox(height: 12),
                    ],
                  // Los campos de la vista de lista validan también en la
                  // figura: se mantienen en el árbol sin mostrarse
                  if (_verFigura)
                    Offstage(
                      child: Column(
                        children: [
                          for (final m in MeasuresCatalog.campos(_genero))
                            _CampoMedida(
                              clave: m.clave,
                              campos: _campos,
                              onCambio: () {},
                            ),
                        ],
                      ),
                    ),
                  TextFormField(
                    controller: _notasCtrl,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: decoracionCampo(
                      'Notas (opcional)',
                      Icons.notes,
                    ).copyWith(
                      hintText: 'Ej: prefiere el pantalón más holgado',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) => BotonGuardar(
                texto: _llenas == 0
                    ? 'Guardar ficha'
                    : 'Guardar $_llenas ${_llenas == 1 ? 'medida' : 'medidas'}',
                guardando: widget.controller.guardando,
                onPressed: _guardar,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dama / Caballero.
class _SelectorGenero extends StatelessWidget {
  final String genero;
  final ValueChanged<String> onCambio;

  const _SelectorGenero({required this.genero, required this.onCambio});

  @override
  Widget build(BuildContext context) {
    Widget opcion(String valor, String texto, IconData icono) {
      final activo = genero == valor;
      return Expanded(
        child: Material(
          color: activo ? AppColors.verde : Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: () => onCambio(valor),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: activo ? AppColors.verde : AppColors.borde,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icono,
                      color: activo ? Colors.white : AppColors.textoGris),
                  const SizedBox(width: 8),
                  Text(
                    texto,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: activo ? Colors.white : AppColors.textoOscuro,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        opcion(MeasuresCatalog.dama, 'Dama', Icons.woman),
        const SizedBox(width: 10),
        opcion(MeasuresCatalog.caballero, 'Caballero', Icons.man),
      ],
    );
  }
}

class _Progreso extends StatelessWidget {
  final int llenas;
  final int total;

  const _Progreso({required this.llenas, required this.total});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.verdeSuave,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$llenas de $total medidas',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.verde,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : llenas / total,
              minHeight: 6,
              color: AppColors.verde,
              backgroundColor: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Llena solo las que necesites; puedes completar el resto después. '
            'Todas en centímetros.',
            style: TextStyle(fontSize: 12, color: AppColors.textoGris),
          ),
        ],
      ),
    );
  }
}

class _Seccion extends StatelessWidget {
  final SeccionMedidas seccion;
  final Map<String, TextEditingController> campos;
  final Set<String> camara;
  final ValueChanged<MedidaDef> onComoMedir;
  final VoidCallback onCambio;

  const _Seccion({
    required this.seccion,
    required this.campos,
    required this.camara,
    required this.onComoMedir,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) {
    final llenas = seccion.medidas
        .where((m) => campos[m.clave]!.text.trim().isNotEmpty)
        .length;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borde),
      ),
      child: Theme(
        // Sin las líneas que ExpansionTile dibuja al abrirse
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: true,
          // Los campos alineados a la izquierda aunque la sección tenga uno solo
          expandedAlignment: Alignment.centerLeft,
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          maintainState: true,
          shape: const RoundedRectangleBorder(),
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.verdeSuave,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(seccion.icono, size: 20, color: AppColors.verde),
          ),
          title: Text(
            seccion.titulo,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.textoOscuro,
            ),
          ),
          subtitle: Text(
            '$llenas de ${seccion.medidas.length}',
            style: const TextStyle(fontSize: 12, color: AppColors.textoGris),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          children: [
            LayoutBuilder(
              builder: (context, restricciones) {
                // Dos columnas en pantallas normales, una si es muy angosta
                final columnas = restricciones.maxWidth >= 320 ? 2 : 1;
                final ancho =
                    (restricciones.maxWidth - (columnas - 1) * 12) / columnas;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final m in seccion.medidas)
                      SizedBox(
                        width: ancho,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // El nombre va arriba para que no se corte
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    m.etiqueta,
                                    maxLines: 2,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.textoOscuro,
                                    ),
                                  ),
                                ),
                                if (camara.contains(m.clave)) ...[
                                  const SizedBox(width: 4),
                                  const Icon(Icons.photo_camera_rounded, size: 14, color: AppColors.info),
                                ],
                                if (AnimacionMedida.tiene(m.clave))
                                  IconButton(
                                    onPressed: () => onComoMedir(m),
                                    tooltip: 'Cómo medir',
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                    icon: const Icon(Icons.play_circle_outline_rounded, size: 20, color: AppColors.gold),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            _CampoMedida(
                              clave: m.clave,
                              campos: campos,
                              onCambio: onCambio,
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Campo de una medida: solo números, con el rango de esa medida como
/// pista, y validación de rango y de coherencia con las demás ([campos]).
class _CampoMedida extends StatelessWidget {
  final String clave;
  final Map<String, TextEditingController> campos;
  final VoidCallback onCambio;
  final VoidCallback? onListo;

  const _CampoMedida({
    required this.clave,
    required this.campos,
    required this.onCambio,
    this.onListo,
  });

  String? _validar(String? valor) {
    final unidad = MeasuresCatalog.unidad(clave);
    return validarMedida(valor, unidad: unidad, clave: clave) ??
        validarCoherencia(clave, {for (final e in campos.entries) e.key: e.value.text});
  }

  @override
  Widget build(BuildContext context) {
    final unidad = MeasuresCatalog.unidad(clave);
    final (minimo, maximo) = MeasuresCatalog.rango(clave);
    String texto(double n) => n == n.roundToDouble() ? '${n.toInt()}' : '$n';
    return TextFormField(
      controller: campos[clave],
      onFieldSubmitted: onListo == null ? null : (_) => onListo!(),
      autovalidateMode: AutovalidateMode.onUserInteraction,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
        LengthLimitingTextInputFormatter(6),
      ],
      onChanged: (_) => onCambio(),
      validator: _validar,
      decoration: InputDecoration(
        hintText: unidad == 'm' ? 'Ej: 1.65' : '${texto(minimo)} – ${texto(maximo)}',
        errorMaxLines: 2,
        suffixText: unidad,
        isDense: true,
        filled: true,
        fillColor: AppColors.fondo,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.verde, width: 1.5),
        ),
      ),
    );
  }
}

/// Las medidas que pidió el taller por el chat.
class _AvisoPedidas extends StatelessWidget {
  final List<String> pedidas;
  final VoidCallback? onCamara;

  const _AvisoPedidas({required this.pedidas, this.onCamara});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.warningLight,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.content_cut, size: 18, color: AppColors.warning),
              SizedBox(width: 8),
              Text(
                'Tu taller te pidió estas medidas',
                style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.warning),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            pedidas.map((c) => MeasuresCatalog.etiqueta(c) ?? c).join(', '),
            style: const TextStyle(color: AppColors.textoOscuro),
          ),
          if (onCamara != null) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: onCamara,
              style: FilledButton.styleFrom(backgroundColor: AppColors.warning),
              icon: const Icon(Icons.photo_camera_rounded, size: 18),
              label: const Text('Medirlas con la cámara'),
            ),
          ],
        ],
      ),
    );
  }
}
