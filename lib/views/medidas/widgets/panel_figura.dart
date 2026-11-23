import 'package:flutter/material.dart';
import '../../../core/app_colors.dart';
import '../../../core/catalogo_medidas.dart';
import '../../../core/medicion_corporal.dart';
import '../../../core/talla_sugerida.dart';
import '../camara/medicion_camara.dart';
import 'figura_medidas.dart';

/// Vista "Figura" de la ficha: las medidas de cada sección sobre la
/// silueta de dama o caballero. Al tocar una línea o una fila se edita
/// esa medida; desde aquí también se abre la cámara.
class PanelFiguraMedidas extends StatefulWidget {
  final String genero;
  final Map<String, TextEditingController> campos;

  /// Medidas tomadas con la cámara.
  final Set<String> camara;

  /// Medidas que pidió el taller (se resaltan).
  final List<String> pedidas;
  final ValueChanged<String> onEditar;
  final ValueChanged<List<String>> onCamara;

  /// Secciones con solo las medidas de esta ficha (el cliente puede quitar
  /// las que no necesita o agregar otras). Por defecto, todo el catálogo.
  final List<SeccionMedidas>? secciones;

  /// Quita una medida de la ficha (la ✕ de cada fila).
  final ValueChanged<String>? onQuitar;

  /// Agrega otra medida del catálogo a la ficha.
  final VoidCallback? onAgregar;

  const PanelFiguraMedidas({
    super.key,
    required this.genero,
    required this.campos,
    required this.camara,
    this.pedidas = const [],
    required this.onEditar,
    required this.onCamara,
    this.secciones,
    this.onQuitar,
    this.onAgregar,
  });

  @override
  State<PanelFiguraMedidas> createState() => _PanelFiguraMedidasState();
}

class _PanelFiguraMedidasState extends State<PanelFiguraMedidas> {
  int _seccion = 0;
  String? _seleccionada;

  @override
  void didUpdateWidget(PanelFiguraMedidas old) {
    super.didUpdateWidget(old);
    if (old.genero != widget.genero) {
      _seccion = 0;
      _seleccionada = null;
    }
  }

  String _valor(String clave) => widget.campos[clave]?.text.trim() ?? '';

  void _tocar(String clave) {
    setState(() => _seleccionada = clave);
    widget.onEditar(clave);
  }

  @override
  Widget build(BuildContext context) {
    final secciones = widget.secciones ?? MeasuresCatalog.secciones(widget.genero);
    final seccion = secciones.isEmpty ? null : secciones[_seccion.clamp(0, secciones.length - 1)];
    final claves = [for (final m in seccion?.medidas ?? const <MedidaDef>[]) m.clave];
    final datos = {for (final m in MeasuresCatalog.campos(widget.genero)) m.clave: _valor(m.clave)};
    final talla = TallaSugerida.calcular(widget.genero, datos);
    final medibles = MedidasCamara.delCatalogo(widget.genero);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _BotonCamara(
          disponible: camaraDisponible,
          onTap: () => widget.onCamara(medibles),
        ),
        if (talla != null) ...[
          const SizedBox(height: 10),
          _Talla(talla: talla),
        ],
        const SizedBox(height: 14),
        if (seccion == null) ...[
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'Esta ficha no tiene medidas. Agrega las que necesites.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textoGris),
            ),
          ),
          if (widget.onAgregar != null) _BotonAgregar(onTap: widget.onAgregar!),
        ] else ...[
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: secciones.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final s = secciones[i];
              final llenas = s.medidas.where((m) => _valor(m.clave).isNotEmpty).length;
              return ChoiceChip(
                label: Text('${s.titulo} · $llenas/${s.medidas.length}'),
                avatar: Icon(s.icono, size: 18, color: i == _seccion ? Colors.white : AppColors.verde),
                selected: i == _seccion,
                showCheckmark: false,
                selectedColor: AppColors.verde,
                backgroundColor: Colors.white,
                side: BorderSide(color: i == _seccion ? AppColors.verde : AppColors.borde),
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: i == _seccion ? Colors.white : AppColors.textoOscuro,
                ),
                onSelected: (_) => setState(() {
                  _seccion = i;
                  _seleccionada = null;
                }),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Container(
          height: 380,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.borde),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: FiguraMedidas(
                  genero: widget.genero,
                  claves: claves,
                  seleccionada: _seleccionada,
                  valores: {
                    for (final c in claves)
                      if (_valor(c).isNotEmpty) c: '${_valor(c)} ${MeasuresCatalog.unidad(c)}',
                  },
                  onSeleccionar: _tocar,
                ),
              ),
              Positioned(
                right: 4,
                top: 0,
                child: Text(
                  _seleccionada == null
                      ? 'Elige una medida'
                      : MeasuresCatalog.etiqueta(_seleccionada!) ?? '',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: _seleccionada == null ? FontWeight.normal : FontWeight.bold,
                    color: _seleccionada == null ? AppColors.textoGris : AppColors.goldDark,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final m in seccion.medidas)
          _FilaMedida(
            medida: m,
            valor: _valor(m.clave),
            deCamara: widget.camara.contains(m.clave),
            pedida: widget.pedidas.contains(m.clave),
            seleccionada: _seleccionada == m.clave,
            onTap: () => _tocar(m.clave),
            onQuitar: widget.onQuitar == null ? null : () => widget.onQuitar!(m.clave),
          ),
        if (widget.onAgregar != null) _BotonAgregar(onTap: widget.onAgregar!),
        ],
      ],
    );
  }
}

class _BotonCamara extends StatelessWidget {
  final bool disponible;
  final VoidCallback onTap;

  const _BotonCamara({required this.disponible, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [AppColors.primaryGreen, AppColors.accentGreen]),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.photo_camera_rounded, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Medirme con la cámara',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        disponible
                            ? 'Elige tu prenda y mide solo lo que necesita'
                            : 'Disponible en la app de Android y iPhone',
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Talla extends StatelessWidget {
  final TallaSugerida talla;
  const _Talla({required this.talla});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: AppColors.gold, shape: BoxShape.circle),
            child: Text(
              talla.talla,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Talla sugerida',
                  style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.goldDark),
                ),
                Text(
                  'Orientativa, según ${talla.basadaEn.join(', ').toLowerCase()}. '
                  'Tu prenda se hace a tu medida.',
                  style: const TextStyle(fontSize: 12, color: AppColors.textoGris),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilaMedida extends StatelessWidget {
  final MedidaDef medida;
  final String valor;
  final bool deCamara;
  final bool pedida;
  final bool seleccionada;
  final VoidCallback onTap;
  final VoidCallback? onQuitar;

  const _FilaMedida({
    required this.medida,
    required this.valor,
    required this.deCamara,
    required this.pedida,
    required this.seleccionada,
    required this.onTap,
    this.onQuitar,
  });

  @override
  Widget build(BuildContext context) {
    final lleno = valor.isNotEmpty;
    final color = !lleno
        ? AppColors.textoGris
        : deCamara
            ? AppColors.info
            : AppColors.accentGreen;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: pedida && !lleno ? AppColors.warningLight : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: seleccionada ? AppColors.gold : AppColors.borde,
                width: seleccionada ? 1.6 : 1,
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: seleccionada ? AppColors.gold.withValues(alpha: 0.2) : color.withValues(alpha: 0.12),
                  child: Icon(
                    !lleno
                        ? Icons.straighten_rounded
                        : deCamara
                            ? Icons.photo_camera_rounded
                            : Icons.check_rounded,
                    size: 15,
                    color: seleccionada ? AppColors.goldDark : color,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        medida.etiqueta,
                        style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textoOscuro),
                      ),
                      if (pedida)
                        const Text(
                          'Te la pidió tu taller',
                          style: TextStyle(fontSize: 11, color: AppColors.warning, fontWeight: FontWeight.w600),
                        ),
                    ],
                  ),
                ),
                if (deCamara && lleno) ...[
                  const Icon(Icons.photo_camera_rounded, size: 16, color: AppColors.info),
                  const SizedBox(width: 6),
                ],
                Text(
                  lleno ? '$valor ${medida.unidad}' : 'Agregar',
                  style: TextStyle(
                    fontWeight: lleno ? FontWeight.bold : FontWeight.w500,
                    color: lleno ? AppColors.textoOscuro : AppColors.verde,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right_rounded, color: AppColors.textoGris, size: 20),
                if (onQuitar != null)
                  IconButton(
                    tooltip: 'Quitar de la ficha',
                    onPressed: onQuitar,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close_rounded, color: AppColors.textoGris, size: 18),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Agregar otra medida" debajo de las medidas de la ficha.
class _BotonAgregar extends StatelessWidget {
  final VoidCallback onTap;

  const _BotonAgregar({required this.onTap});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: onTap,
          style: TextButton.styleFrom(foregroundColor: AppColors.verde),
          icon: const Icon(Icons.add_circle_outline_rounded),
          label: const Text('Agregar otra medida', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
      );
}
