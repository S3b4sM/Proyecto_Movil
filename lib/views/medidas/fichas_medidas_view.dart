import 'package:flutter/material.dart';
import '../../controllers/medidas_controller.dart';
import '../../core/app_colors.dart';
import '../../core/catalogo_medidas.dart';
import '../../core/formatos.dart';
import '../../models/ficha_medidas.dart';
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
    // Medidas registradas en el orden del catálogo
    final valores = [
      for (final m in MeasuresCatalog.campos(ficha.genero))
        if (ficha.datos.containsKey(m.clave))
          (m.etiqueta, '${ficha.datos[m.clave]!} ${m.unidad}'),
    ];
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
                    onSelected: (v) => v == 'editar' ? _editar() : _eliminar(),
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'editar', child: Text('Editar medidas')),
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
                        for (final (etiqueta, valor) in visibles)
                          SizedBox(
                            width: ancho,
                            child: _Valor(etiqueta: etiqueta, valor: valor),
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
                        : const Color(0xFFB45309),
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
                            : const Color(0xFFB45309),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Valor extends StatelessWidget {
  final String etiqueta;
  final String valor;

  const _Valor({required this.etiqueta, required this.valor});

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
          Text(
            valor,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.textoOscuro,
            ),
          ),
        ],
      ),
    );
  }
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
