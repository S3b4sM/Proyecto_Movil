import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../core/catalogo_medidas.dart';
import '../../core/prendas.dart';

/// Antes de medirse: el cliente elige la prenda que se va a hacer y ajusta
/// la lista de medidas (quita las que no necesita o agrega otras). Así no
/// se toman medidas innecesarias. Devuelve la [SeleccionPrenda] o null si
/// cancela.
Future<SeleccionPrenda?> elegirPrenda(BuildContext context, {required String genero}) {
  return Navigator.of(context).push<SeleccionPrenda>(
    MaterialPageRoute(builder: (_) => ElegirPrendaView(genero: genero)),
  );
}

class ElegirPrendaView extends StatefulWidget {
  final String genero;

  const ElegirPrendaView({super.key, required this.genero});

  @override
  State<ElegirPrendaView> createState() => _ElegirPrendaViewState();
}

class _ElegirPrendaViewState extends State<ElegirPrendaView> {
  /// Prenda elegida; null mientras se elige (o si quiere todas las medidas).
  Prenda? _prenda;

  /// Medidas que se van a tomar, en orden.
  List<String> _claves = [];

  bool get _eligiendo => _prenda == null;

  List<Prenda> get _prendas => CatalogoPrendas.de(widget.genero);

  void _elegir(Prenda prenda) => setState(() {
        _prenda = prenda;
        _claves = CatalogoPrendas.medidasDe(prenda, widget.genero);
      });

  void _todas() => Navigator.of(context).pop(SeleccionPrenda(
        prenda: null,
        claves: [for (final m in MeasuresCatalog.campos(widget.genero)) m.clave],
      ));

  void _quitar(String clave) => setState(() => _claves.remove(clave));

  Future<void> _agregar() async {
    final disponibles = [
      for (final m in MeasuresCatalog.campos(widget.genero))
        if (!_claves.contains(m.clave) && m.clave != 'estatura') m,
    ];
    final elegida = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 24),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Text(
                'Agregar una medida',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textoOscuro),
              ),
            ),
            for (final m in disponibles)
              ListTile(
                leading: _IconoTipo(clave: m.clave),
                title: Text(m.etiqueta, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(m.ayuda, maxLines: 2, overflow: TextOverflow.ellipsis),
                onTap: () => Navigator.pop(ctx, m.clave),
              ),
          ],
        ),
      ),
    );
    if (elegida == null || !mounted) return;
    // Va al final: la lista que ya estaba viendo no cambia de orden
    setState(() => _claves.add(elegida));
  }

  void _continuar() =>
      Navigator.of(context).pop(SeleccionPrenda(prenda: _prenda, claves: List.of(_claves)));

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Atrás desde la lista de medidas vuelve a elegir la prenda
      canPop: _eligiendo,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _prenda = null);
      },
      child: Scaffold(
        backgroundColor: AppColors.fondo,
        appBar: AppBar(
          backgroundColor: AppColors.fondo,
          surfaceTintColor: Colors.transparent,
          foregroundColor: AppColors.textoOscuro,
          title: Text(
            _eligiendo ? '¿Qué prenda te vas a hacer?' : 'Medidas para ${_prenda!.nombre.toLowerCase()}',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: _eligiendo ? _buildPrendas() : _buildMedidas(),
          ),
        ),
        bottomNavigationBar: _eligiendo ? null : _buildBoton(),
      ),
    );
  }

  Widget _buildPrendas() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        const Text(
          'Así solo te tomamos las medidas que necesita tu prenda.',
          style: TextStyle(fontSize: 14, color: AppColors.textoGris),
        ),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.15,
          children: [
            for (final p in _prendas)
              _TarjetaPrenda(
                prenda: p,
                medidas: CatalogoPrendas.medidasDe(p, widget.genero).length,
                onTap: () => _elegir(p),
              ),
          ],
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _todas,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.verde,
            minimumSize: const Size.fromHeight(50),
            side: const BorderSide(color: AppColors.borde),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          icon: const Icon(Icons.list_alt_rounded),
          label: const Text('Tomar todas las medidas', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  Widget _buildMedidas() {
    final camara = CatalogoPrendas.conCamara(_claves).length;
    final mano = _claves.length - camara;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Text(
          'Quita las que no necesites o agrega otras. '
          '${camara > 0 ? 'La cámara toma $camara' : 'Ninguna se toma con la cámara'}'
          '${mano > 0 ? ' y $mano ${mano == 1 ? 'la escribes' : 'las escribes'} a mano (son largos a tu gusto).' : '.'}',
          style: const TextStyle(fontSize: 14, color: AppColors.textoGris, height: 1.35),
        ),
        const SizedBox(height: 12),
        if (_claves.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'No hay medidas en la lista. Agrega al menos una.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textoGris),
            ),
          ),
        for (final clave in _claves)
          _FilaMedidaPrenda(clave: clave, onQuitar: () => _quitar(clave)),
        const SizedBox(height: 4),
        TextButton.icon(
          onPressed: _agregar,
          style: TextButton.styleFrom(foregroundColor: AppColors.verde),
          icon: const Icon(Icons.add_circle_outline_rounded),
          label: const Text('Agregar otra medida', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  Widget _buildBoton() {
    final camara = CatalogoPrendas.conCamara(_claves).length;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton.icon(
          onPressed: _claves.isEmpty ? null : _continuar,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.verde,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          icon: Icon(camara > 0 ? Icons.photo_camera_rounded : Icons.edit_rounded),
          label: Text(
            camara > 0
                ? 'Medir $camara ${camara == 1 ? 'medida' : 'medidas'} con la cámara'
                : 'Escribir las medidas',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
      ),
    );
  }
}

class _TarjetaPrenda extends StatelessWidget {
  final Prenda prenda;
  final int medidas;
  final VoidCallback onTap;

  const _TarjetaPrenda({required this.prenda, required this.medidas, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borde),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: AppColors.verdeSuave, borderRadius: BorderRadius.circular(12)),
                child: Icon(prenda.icono, color: AppColors.verde),
              ),
              const Spacer(),
              Text(
                prenda.nombre,
                style: const TextStyle(
                  fontFamily: 'Cormorant',
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textoOscuro,
                ),
              ),
              Text(
                '$medidas ${medidas == 1 ? 'medida' : 'medidas'}',
                style: const TextStyle(fontSize: 12.5, color: AppColors.textoGris),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ícono que distingue si la medida se toma con la cámara o a mano.
class _IconoTipo extends StatelessWidget {
  final String clave;

  const _IconoTipo({required this.clave});

  @override
  Widget build(BuildContext context) {
    final camara = CatalogoPrendas.conCamara([clave]).isNotEmpty;
    return CircleAvatar(
      radius: 16,
      backgroundColor: camara ? AppColors.infoLight : AppColors.warningLight,
      child: Icon(
        camara ? Icons.photo_camera_rounded : Icons.edit_rounded,
        size: 16,
        color: camara ? AppColors.info : AppColors.warning,
      ),
    );
  }
}

class _FilaMedidaPrenda extends StatelessWidget {
  final String clave;
  final VoidCallback onQuitar;

  const _FilaMedidaPrenda({required this.clave, required this.onQuitar});

  @override
  Widget build(BuildContext context) {
    final camara = CatalogoPrendas.conCamara([clave]).isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borde),
        ),
        child: Row(
          children: [
            _IconoTipo(clave: clave),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    MeasuresCatalog.etiqueta(clave) ?? clave,
                    style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textoOscuro),
                  ),
                  Text(
                    camara ? 'Con la cámara' : 'A mano: el largo que quieras',
                    style: TextStyle(fontSize: 12, color: camara ? AppColors.info : AppColors.warning),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Quitar',
              onPressed: onQuitar,
              icon: const Icon(Icons.close_rounded, color: AppColors.textoGris),
            ),
          ],
        ),
      ),
    );
  }
}
