import 'package:flutter/material.dart';
import '../../controllers/medidas_controller.dart';
import '../../core/app_colors.dart';
import '../../core/catalogo_medidas.dart';
import '../../core/formatos.dart';
import '../../core/talla_sugerida.dart';
import '../../models/ficha_medidas.dart';
import '../../models/historial_medida.dart';
import 'compartir_ficha.dart';
import 'ficha_medidas_form_view.dart';

/// Página "Mis medidas" (o las medidas de un cliente): lista de fichas
/// con botón para agregar.
class FichasMedidasView extends StatefulWidget {
  final MedidasController controller;
  final String titulo;

  const FichasMedidasView({
    super.key,
    required this.controller,
    this.titulo = 'Mis medidas',
  });

  @override
  State<FichasMedidasView> createState() => _FichasMedidasViewState();
}

class _FichasMedidasViewState extends State<FichasMedidasView> {
  @override
  void initState() {
    super.initState();
    widget.controller.cargar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        backgroundColor: AppColors.fondo,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.textoOscuro,
        title: Text(
          widget.titulo,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => agregarFicha(context, widget.controller),
        backgroundColor: AppColors.verde,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nueva ficha',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: RefreshIndicator(
        onRefresh: widget.controller.cargar,
        color: AppColors.verde,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: FichasMedidasLista(controller: widget.controller),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Abre el formulario de una ficha nueva y avisa si se guardó.
Future<void> agregarFicha(BuildContext context, MedidasController c) async {
  final messenger = ScaffoldMessenger.of(context);
  final guardada = await abrirFormularioFicha(context, c);
  if (guardada == true) {
    messenger.showSnackBar(const SnackBar(
      content: Text('Ficha de medidas guardada'),
      backgroundColor: AppColors.verde,
    ));
  }
}

/// El cliente abre las medidas que le pidió su taller (desde el chat): en
/// su ficha más reciente del género que corresponde, o en una nueva.
/// Devuelve true si guardó.
Future<bool> abrirMedidasPedidas(BuildContext context, List<String> pedidas) async {
  final navigator = Navigator.of(context);
  final controller = MedidasController.miCuenta();
  try {
    await controller.cargar();
    final caballero = MeasuresCatalog.campos(MeasuresCatalog.caballero).map((m) => m.clave).toSet();
    final genero = pedidas.every(caballero.contains) ? null : MeasuresCatalog.dama;
    final ficha = controller.fichas
        .where((f) => f.perfilId != null && (genero == null || f.genero == genero))
        .firstOrNull;
    if (!navigator.mounted) return false;
    final guardada = await navigator.push<bool>(
      MaterialPageRoute(
        builder: (_) => FichaMedidasFormView(controller: controller, existente: ficha, pedidas: pedidas),
      ),
    );
    return guardada == true;
  } finally {
    controller.dispose();
  }
}

/// El cliente elige cuál de sus fichas enviar por el chat (o crea una si
/// no tiene). Devuelve la ficha elegida, o null si canceló.
Future<FichaMedidas?> elegirFichaParaEnviar(BuildContext context) async {
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final controller = MedidasController.miCuenta();
  try {
    await controller.cargar();
    if (controller.errorCarga != null) {
      messenger.showSnackBar(SnackBar(content: Text(controller.errorCarga!), backgroundColor: AppColors.error));
      return null;
    }
    List<FichaMedidas> conMedidas() =>
        [for (final f in controller.fichas) if (f.perfilId != null && f.datos.isNotEmpty) f];

    if (conMedidas().isEmpty) {
      if (!navigator.mounted) return null;
      final guardada = await navigator.push<bool>(
        MaterialPageRoute(builder: (_) => FichaMedidasFormView(controller: controller)),
      );
      if (guardada != true) return null;
      return conMedidas().firstOrNull;
    }
    if (!navigator.mounted) return null;
    return await showModalBottomSheet<FichaMedidas>(
      context: navigator.context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            children: [
              const Text(
                'Enviar mis medidas',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textoOscuro),
              ),
              const SizedBox(height: 4),
              const Text(
                'Tu taller recibe una copia de la ficha que elijas.',
                style: TextStyle(color: AppColors.textoGris),
              ),
              const SizedBox(height: 14),
              for (final f in conMedidas())
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: AppColors.fondo,
                    borderRadius: BorderRadius.circular(14),
                    child: ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      leading: CircleAvatar(
                        backgroundColor: AppColors.verdeSuave,
                        child: Icon(
                          f.genero == MeasuresCatalog.caballero ? Icons.man : Icons.woman,
                          color: AppColors.verde,
                        ),
                      ),
                      title: Text(f.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        '${f.datos.length} ${f.datos.length == 1 ? 'medida' : 'medidas'} · '
                        'actualizada ${fechaCorta(f.updatedAt)}',
                      ),
                      trailing: const Icon(Icons.send_rounded, color: AppColors.verde),
                      onTap: () => Navigator.pop(ctx, f),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  } finally {
    controller.dispose();
  }
}

/// Lista de fichas (sin Scaffold), reutilizable dentro de otras pantallas.
class FichasMedidasLista extends StatelessWidget {
  final MedidasController controller;

  const FichasMedidasLista({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (controller.cargando && controller.fichas.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(32),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.verde),
            ),
          );
        }
        if (controller.errorCarga != null && controller.fichas.isEmpty) {
          return _Aviso(
            icono: Icons.cloud_off,
            titulo: 'No se pudieron cargar las medidas',
            texto: controller.errorCarga!,
            accion: 'Reintentar',
            onAccion: controller.cargar,
          );
        }
        if (controller.fichas.isEmpty) {
          return _Aviso(
            icono: Icons.straighten,
            titulo: controller.esVistaTaller
                ? 'Aún no tiene medidas'
                : 'Aún no registras tus medidas',
            texto: controller.esVistaTaller
                ? 'Toma sus medidas y guárdalas aquí. '
                    'No hace falta llenarlas todas.'
                : 'Guarda tus medidas una vez y tus talleres podrán usarlas. '
                    'No hace falta llenarlas todas.',
            accion: 'Agregar medidas',
            onAccion: () => agregarFicha(context, controller),
          );
        }
        return Column(
          children: [
            for (final ficha in controller.fichas) ...[
              _FichaCard(controller: controller, ficha: ficha),
              const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }
}

class _FichaCard extends StatefulWidget {
  final MedidasController controller;
  final FichaMedidas ficha;

  const _FichaCard({required this.controller, required this.ficha});

  @override
  State<_FichaCard> createState() => _FichaCardState();
}

class _FichaCardState extends State<_FichaCard> {
  static const _visiblesInicial = 6;
  bool _expandida = false;

  Future<void> _editar() async {
    final messenger = ScaffoldMessenger.of(context);
    final guardada = await abrirFormularioFicha(
      context,
      widget.controller,
      existente: widget.ficha,
    );
    if (guardada == true) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Medidas actualizadas'),
        backgroundColor: AppColors.verde,
      ));
    }
  }

  Future<void> _eliminar() async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar ficha'),
        content: Text('Se borrará "${widget.ficha.nombre}" con todas sus medidas.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    final error = await widget.controller.eliminar(widget.ficha);
    messenger.showSnackBar(SnackBar(
      content: Text(error ?? 'Ficha eliminada'),
      backgroundColor: error == null ? AppColors.verde : AppColors.error,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final ficha = widget.ficha;
    // Medidas registradas en el orden del catálogo (las creadas por el
    // cliente, al final)
    final valores = [
      for (final m in MeasuresCatalog.camposCon(ficha.genero, ficha.datos.keys))
        if (ficha.datos.containsKey(m.clave))
          (m.etiqueta, '${ficha.datos[m.clave]!} ${m.unidad}', ficha.camara.containsKey(m.clave)),
    ];
    final talla = TallaSugerida.calcular(ficha.genero, ficha.datos);
    final cambios = widget.controller.cambios(ficha);
    final deCamara = ficha.camara.keys.where(ficha.datos.containsKey).length;
    final visibles =
        _expandida ? valores : valores.take(_visiblesInicial).toList();
    final editor = widget.controller.editor(ficha);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: _editar,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borde),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.verdeSuave,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      ficha.esDama ? Icons.woman : Icons.man,
                      color: AppColors.verde,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ficha.nombre,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textoOscuro,
                          ),
                        ),
                        Text(
                          '${ficha.esDama ? 'Dama' : 'Caballero'} · '
                          '${ficha.registradas} de ${ficha.total} medidas',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textoGris,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (v) => switch (v) {
                      'editar' => _editar(),
                      'compartir' => compartirFichaConTaller(context, ficha),
                      _ => _eliminar(),
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'editar', child: Text('Editar medidas')),
                      if (_puedeCompartir)
                        const PopupMenuItem(value: 'compartir', child: Text('Compartir con mi taller')),
                      if (widget.controller.puedeEliminar(ficha))
                        const PopupMenuItem(
                          value: 'eliminar',
                          child: Text('Eliminar',
                              style: TextStyle(color: AppColors.error)),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ficha.total == 0 ? 0 : ficha.registradas / ficha.total,
                  minHeight: 5,
                  color: AppColors.verde,
                  backgroundColor: AppColors.verdeSuave,
                ),
              ),
              if (talla != null || deCamara > 0) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (talla != null)
                      _Etiqueta(
                        icono: Icons.checkroom_rounded,
                        texto: 'Talla sugerida ${talla.talla}',
                        color: AppColors.goldDark,
                        fondo: AppColors.cream,
                      ),
                    if (deCamara > 0)
                      _Etiqueta(
                        icono: Icons.photo_camera_rounded,
                        texto: deCamara == 1 ? '1 medida con cámara' : '$deCamara medidas con cámara',
                        color: AppColors.info,
                        fondo: AppColors.infoLight,
                      ),
                  ],
                ),
              ],
              if (valores.isEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Sin medidas todavía. Toca para agregarlas.',
                  style: TextStyle(color: AppColors.textoGris),
                ),
              ] else ...[
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, r) {
                    final ancho = (r.maxWidth - 10) / 2;
                    return Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        for (final (etiqueta, valor, deCamara) in visibles)
                          SizedBox(
                            width: ancho,
                            child: _Valor(etiqueta: etiqueta, valor: valor, deCamara: deCamara),
                          ),
                      ],
                    );
                  },
                ),
                if (valores.length > _visiblesInicial)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => setState(() => _expandida = !_expandida),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.verde,
                        padding: EdgeInsets.zero,
                      ),
                      child: Text(_expandida
                          ? 'Ver menos'
                          : 'Ver las ${valores.length} medidas'),
                    ),
                  ),
              ],
              if (cambios.isNotEmpty) ...[
                const SizedBox(height: 8),
                _CambiosRecientes(
                  cambios: cambios,
                  onVerTodo: () => _verHistorial(context, ficha, widget.controller.historial[ficha.id] ?? const []),
                ),
              ],
              if (ficha.notas != null) ...[
                const SizedBox(height: 8),
                Text(
                  ficha.notas!,
                  style: const TextStyle(
                    fontSize: 13,
                    fontStyle: FontStyle.italic,
                    color: AppColors.textoGris,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    editor == EditorFicha.yo
                        ? Icons.history
                        : Icons.edit_note,
                    size: 16,
                    color: editor == EditorFicha.yo
                        ? AppColors.textoGris
                        : const Color(0xFFA8762A),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${switch (editor) {
                        EditorFicha.yo => 'Actualizada',
                        EditorFicha.cliente => 'Actualizada por el cliente',
                        EditorFicha.taller => 'Ajustada por el taller',
                      }} el ${fechaCorta(ficha.updatedAt)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: editor == EditorFicha.yo
                            ? AppColors.textoGris
                            : const Color(0xFFA8762A),
                      ),
                    ),
                  ),
                ],
              ),
              if (_puedeCompartir) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => compartirFichaConTaller(context, ficha),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.verde,
                    side: const BorderSide(color: AppColors.verde),
                    minimumSize: const Size.fromHeight(44),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: const Text('Compartir con mi taller', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Solo el cliente comparte sus fichas (el taller ya las ve), y solo si
  /// tienen medidas.
  bool get _puedeCompartir => !widget.controller.esVistaTaller && widget.ficha.datos.isNotEmpty;
}

class _Valor extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final bool deCamara;

  const _Valor({required this.etiqueta, required this.valor, this.deCamara = false});

  @override
  Widget build(BuildContext context) {
    // Nombre arriba y valor abajo: los nombres largos no tapan el valor
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.fondo,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            etiqueta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: AppColors.textoGris),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Text(
                valor,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textoOscuro,
                ),
              ),
              if (deCamara) ...[
                const SizedBox(width: 6),
                const Tooltip(
                  message: 'Medida con cámara',
                  child: Icon(Icons.photo_camera_rounded, size: 14, color: AppColors.info),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _Etiqueta extends StatelessWidget {
  final IconData icono;
  final String texto;
  final Color color;
  final Color fondo;

  const _Etiqueta({required this.icono, required this.texto, required this.color, required this.fondo});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 14, color: color),
          const SizedBox(width: 5),
          Text(texto, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }
}

/// "Cintura +2 cm desde el 3 mar" (los dos cambios más recientes).
class _CambiosRecientes extends StatelessWidget {
  final List<CambioMedida> cambios;
  final VoidCallback onVerTodo;

  const _CambiosRecientes({required this.cambios, required this.onVerTodo});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 4),
      decoration: BoxDecoration(
        color: AppColors.purpleLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final c in cambios.take(2))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Icon(
                    c.diferencia > 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                    size: 16,
                    color: AppColors.purple,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${MeasuresCatalog.etiqueta(c.clave) ?? c.clave}: ${c.texto} '
                      '${MeasuresCatalog.unidad(c.clave)} desde el ${fechaCorta(c.desde)}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textoOscuro),
                    ),
                  ),
                ],
              ),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: onVerTodo,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.purple,
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('Ver historial'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Todos los valores que ha tenido cada medida de la ficha.
void _verHistorial(BuildContext context, FichaMedidas ficha, List<RegistroMedida> registros) {
  final porClave = <String, List<RegistroMedida>>{};
  for (final r in registros) {
    porClave.putIfAbsent(r.clave, () => []).add(r);
  }
  final claves = [
    for (final m in MeasuresCatalog.camposCon(ficha.genero, {...ficha.datos.keys, ...porClave.keys}))
      if ((porClave[m.clave]?.length ?? 0) > 1) m.clave,
  ];

  showModalBottomSheet<void>(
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
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          Text(
            'Historial de "${ficha.nombre}"',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textoOscuro),
          ),
          const SizedBox(height: 4),
          const Text(
            'Cada vez que una medida cambia queda registrada.',
            style: TextStyle(fontSize: 13, color: AppColors.textoGris),
          ),
          const SizedBox(height: 16),
          if (claves.isEmpty)
            const Text('Todavía no hay cambios.', style: TextStyle(color: AppColors.textoGris)),
          for (final clave in claves) ...[
            Text(
              MeasuresCatalog.etiqueta(clave) ?? clave,
              style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textoOscuro),
            ),
            const SizedBox(height: 6),
            for (final r in porClave[clave]!.reversed)
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 6),
                child: Row(
                  children: [
                    Icon(
                      r.deCamara ? Icons.photo_camera_rounded : Icons.edit_outlined,
                      size: 15,
                      color: r.deCamara ? AppColors.info : AppColors.textoGris,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        r.valor == null ? 'Se borró' : '${r.valor} ${MeasuresCatalog.unidad(clave)}',
                        style: const TextStyle(color: AppColors.textoOscuro),
                      ),
                    ),
                    Text(fechaConAnio(r.fecha), style: const TextStyle(fontSize: 12, color: AppColors.textoGris)),
                  ],
                ),
              ),
            const Divider(height: 20),
          ],
        ],
      ),
    ),
  );
}

class _Aviso extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String texto;
  final String? accion;
  final VoidCallback? onAccion;

  const _Aviso({
    required this.icono,
    required this.titulo,
    required this.texto,
    this.accion,
    this.onAccion,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borde),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: AppColors.verdeSuave,
              shape: BoxShape.circle,
            ),
            child: Icon(icono, color: AppColors.verde),
          ),
          const SizedBox(height: 12),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textoOscuro,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textoGris, height: 1.4),
          ),
          if (accion != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAccion,
              style: FilledButton.styleFrom(backgroundColor: AppColors.verde),
              icon: const Icon(Icons.add_rounded),
              label: Text(accion!),
            ),
          ],
        ],
      ),
    );
  }
}
