import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../core/catalogo_medidas.dart';
import '../../core/prendas.dart';

/// Antes de medirse: el cliente (o el sastre) elige la prenda que se va a
/// hacer y ajusta la lista de medidas (quita las que no necesita o agrega
/// otras). Así no se toman medidas innecesarias. Si la prenda no está en la
/// lista, la escribe; queda guardada como una opción más. Devuelve la [SeleccionPrenda] o null si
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

  /// Prendas que el usuario escribió antes (guardadas en el celular).
  List<Prenda> _propias = [];

  @override
  void initState() {
    super.initState();
    PrendasPropias.cargar(widget.genero).then((lista) {
      if (mounted) setState(() => _propias = lista);
    });
  }

  void _elegir(Prenda prenda) => setState(() {
        _prenda = prenda;
        _claves = CatalogoPrendas.medidasDe(prenda, widget.genero);
      });

  /// Escribe una prenda que no está en la lista.
  Future<void> _escribirPrenda() async {
    final usados = {for (final p in [..._prendas, ..._propias]) p.nombre.toLowerCase()};
    final nombre = await showDialog<String>(
      context: context,
      builder: (_) => _DialogoPrendaNueva(nombresUsados: usados),
    );
    if (nombre == null || !mounted) return;
    _elegir(Prenda.propia(nombre));
  }

  Future<void> _eliminarPropia(Prenda prenda) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Quitar "${prenda.nombre}"'),
        content: const Text('Dejará de aparecer en la lista de prendas.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    final lista = await PrendasPropias.eliminar(widget.genero, prenda);
    if (mounted) setState(() => _propias = lista);
  }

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

  Future<void> _continuar() async {
    var prenda = _prenda!;
    if (prenda.esPropia) {
      // Queda como opción, con las medidas que se eligieron
      prenda = Prenda.propia(prenda.nombre, List.of(_claves));
      await PrendasPropias.guardar(widget.genero, prenda);
    }
    if (!mounted) return;
    Navigator.of(context).pop(SeleccionPrenda(prenda: prenda, claves: List.of(_claves)));
  }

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
            for (final p in [..._prendas, ..._propias])
              _TarjetaPrenda(
                prenda: p,
                medidas: CatalogoPrendas.medidasDe(p, widget.genero).length,
                onTap: () => _elegir(p),
                onEliminar: p.esPropia ? () => _eliminarPropia(p) : null,
              ),
            _TarjetaOtraPrenda(onTap: _escribirPrenda),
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
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              _prenda!.esPropia
                  ? 'Agrega las medidas que necesita esta prenda. En la ficha también puedes crear medidas nuevas.'
                  : 'No hay medidas en la lista. Agrega al menos una.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textoGris),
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
          onPressed: _claves.isEmpty && !_prenda!.esPropia ? null : _continuar,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.verde,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          icon: Icon(camara > 0 ? Icons.photo_camera_rounded : Icons.edit_rounded),
          label: Text(
            camara > 0
                ? 'Medir $camara ${camara == 1 ? 'medida' : 'medidas'} con la cámara'
                : _claves.isEmpty
                    ? 'Continuar a la ficha'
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

  /// Solo en las prendas escritas por el usuario.
  final VoidCallback? onEliminar;

  const _TarjetaPrenda({required this.prenda, required this.medidas, required this.onTap, this.onEliminar});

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
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(color: AppColors.verdeSuave, borderRadius: BorderRadius.circular(12)),
                    child: Icon(prenda.icono, color: AppColors.verde),
                  ),
                  const Spacer(),
                  if (onEliminar != null)
                    IconButton(
                      tooltip: 'Quitar prenda',
                      visualDensity: VisualDensity.compact,
                      onPressed: onEliminar,
                      icon: const Icon(Icons.close_rounded, size: 20, color: AppColors.textoGris),
                    ),
                ],
              ),
              const Spacer(),
              Text(
                prenda.nombre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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

/// Tarjeta para escribir una prenda que no está en la lista.
class _TarjetaOtraPrenda extends StatelessWidget {
  final VoidCallback onTap;

  const _TarjetaOtraPrenda({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.verdeSuave,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.verde.withValues(alpha: 0.35)),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 23,
                backgroundColor: AppColors.verde,
                child: Icon(Icons.add_rounded, color: Colors.white),
              ),
              Spacer(),
              Text(
                'Otra prenda',
                style: TextStyle(
                  fontFamily: 'Cormorant',
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textoOscuro,
                ),
              ),
              Text('Escríbela tú', style: TextStyle(fontSize: 12.5, color: AppColors.textoGris)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pide el nombre de una prenda nueva (no repetido).
class _DialogoPrendaNueva extends StatefulWidget {
  /// Nombres en minúscula que ya están en la lista.
  final Set<String> nombresUsados;

  const _DialogoPrendaNueva({required this.nombresUsados});

  @override
  State<_DialogoPrendaNueva> createState() => _DialogoPrendaNuevaState();
}

class _DialogoPrendaNuevaState extends State<_DialogoPrendaNueva> {
  final _formulario = GlobalKey<FormState>();
  final _nombre = TextEditingController();

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  void _aceptar() {
    if (!_formulario.currentState!.validate()) return;
    Navigator.pop(context, _nombre.text.trim().replaceAll(RegExp(r'\s+'), ' '));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Otra prenda'),
      content: Form(
        key: _formulario,
        child: TextFormField(
          controller: _nombre,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          maxLength: 40,
          decoration: const InputDecoration(
            labelText: 'Nombre de la prenda',
            hintText: 'Ej: Guayabera, overol, toga',
          ),
          validator: (v) {
            final t = (v ?? '').trim();
            if (t.isEmpty) return 'Escribe el nombre';
            if (widget.nombresUsados.contains(t.toLowerCase())) return 'Esa prenda ya está en la lista';
            return null;
          },
          onFieldSubmitted: (_) => _aceptar(),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: _aceptar,
          style: FilledButton.styleFrom(backgroundColor: AppColors.verde),
          child: const Text('Continuar'),
        ),
      ],
    );
  }
}
