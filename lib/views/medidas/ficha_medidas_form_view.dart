import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../controllers/medidas_controller.dart';
import '../../core/app_colors.dart';
import '../../core/catalogo_medidas.dart';
import '../../models/ficha_medidas.dart';
import '../../shared/widgets/formulario_widgets.dart';

/// Abre el formulario de una ficha (nueva o [existente]). Devuelve true
/// si se guardó.
Future<bool?> abrirFormularioFicha(
  BuildContext context,
  MedidasController controller, {
  FichaMedidas? existente,
}) {
  return Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (_) =>
          FichaMedidasFormView(controller: controller, existente: existente),
    ),
  );
}

/// Formulario de una ficha de medidas de dama o caballero. Ninguna medida
/// es obligatoria: se guarda lo que se haya llenado.
class FichaMedidasFormView extends StatefulWidget {
  final MedidasController controller;
  final FichaMedidas? existente;

  const FichaMedidasFormView({
    super.key,
    required this.controller,
    this.existente,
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
  bool _mostrarGuia = false;
  bool _cambios = false;

  bool get _editando => widget.existente != null;

  @override
  void initState() {
    super.initState();
    final f = widget.existente;
    _genero = f?.genero ?? MeasuresCatalog.dama;
    _nombreCtrl = TextEditingController(
      text: f?.nombre ?? (widget.controller.esVistaTaller ? 'Medidas del taller' : 'Mis medidas'),
    );
    _notasCtrl = TextEditingController(text: f?.notas ?? '');
    for (final m in [
      ...MeasuresCatalog.campos(MeasuresCatalog.dama),
      ...MeasuresCatalog.campos(MeasuresCatalog.caballero),
    ]) {
      _campos.putIfAbsent(
        m.clave,
        () => TextEditingController(text: f?.datos[m.clave] ?? '')
          ..addListener(_marcarCambio),
      );
    }
    _nombreCtrl.addListener(_marcarCambio);
    _notasCtrl.addListener(_marcarCambio);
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
                  const SizedBox(height: 16),
                  _Progreso(
                    llenas: _llenas,
                    total: total,
                    mostrarGuia: _mostrarGuia,
                    onGuia: (v) => setState(() => _mostrarGuia = v),
                  ),
                  const SizedBox(height: 16),
                  for (final seccion in MeasuresCatalog.secciones(_genero)) ...[
                    _Seccion(
                      seccion: seccion,
                      campos: _campos,
                      mostrarGuia: _mostrarGuia,
                      onCambio: () => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                  ],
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
  final bool mostrarGuia;
  final ValueChanged<bool> onGuia;

  const _Progreso({
    required this.llenas,
    required this.total,
    required this.mostrarGuia,
    required this.onGuia,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      decoration: BoxDecoration(
        color: AppColors.verdeSuave,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$llenas de $total medidas',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.verde,
                  ),
                ),
              ),
              const Text(
                'Guía',
                style: TextStyle(fontSize: 13, color: AppColors.verde),
              ),
              Switch(
                value: mostrarGuia,
                onChanged: onGuia,
                activeTrackColor: AppColors.verde,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : llenas / total,
                minHeight: 6,
                color: AppColors.verde,
                backgroundColor: Colors.white,
              ),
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
  final bool mostrarGuia;
  final VoidCallback onCambio;

  const _Seccion({
    required this.seccion,
    required this.campos,
    required this.mostrarGuia,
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
                            Text(
                              m.etiqueta,
                              maxLines: 2,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textoOscuro,
                              ),
                            ),
                            const SizedBox(height: 4),
                            _CampoMedida(
                              controller: campos[m.clave]!,
                              ayuda: mostrarGuia ? m.ayuda : null,
                              unidad: m.unidad,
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

class _CampoMedida extends StatelessWidget {
  final TextEditingController controller;
  final String? ayuda;
  final String unidad;
  final VoidCallback onCambio;

  const _CampoMedida({
    required this.controller,
    required this.ayuda,
    required this.unidad,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
      ],
      onChanged: (_) => onCambio(),
      validator: (v) => validarMedida(v, unidad: unidad),
      decoration: InputDecoration(
        hintText: unidad == 'm' ? '1.65' : '—',
        suffixText: unidad,
        helperText: ayuda,
        helperMaxLines: 4,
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
