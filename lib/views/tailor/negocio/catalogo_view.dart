import 'package:flutter/material.dart';
import '../../../controllers/tailor_profile_controller.dart';
import '../../../core/app_colors.dart';
import '../../../models/prenda.dart';
import '../../../shared/widgets/visor_fotos.dart';
import 'negocio_sheets.dart';

/// Catálogo del taller: cuadrícula con las fotos de los trabajos ya
/// realizados y su descripción. Se pueden agregar, cambiar y eliminar.
/// Comparte el controlador de "Mi Negocio", así que se actualiza en
/// tiempo real junto con él.
class CatalogoView extends StatelessWidget {
  final TailorProfileController controller;

  const CatalogoView({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final trabajos = controller.catalogo;
        final conFoto = [for (final t in trabajos) if (t.imagenUrl != null) t.imagenUrl!];

        return Scaffold(
          backgroundColor: AppColors.fondo,
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            centerTitle: true,
            title: const Text(
              'Catálogo',
              style: TextStyle(
                fontFamily: 'Cormorant',
                fontWeight: FontWeight.bold,
                color: AppColors.textoOscuro,
              ),
            ),
          ),
          floatingActionButton: controller.puedeEditar
              ? FloatingActionButton.extended(
                  onPressed: () async {
                    final ok = await mostrarTrabajoCatalogo(context, controller);
                    if (ok == true && context.mounted) {
                      mostrarAviso(context, null, 'Trabajo agregado al catálogo');
                    }
                  },
                  backgroundColor: AppColors.verde,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: const Text('Agregar trabajo'),
                )
              : null,
          body: trabajos.isEmpty
              ? _vacio()
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final columnas = constraints.maxWidth > 700 ? 3 : 2;
                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columnas,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 0.68,
                      ),
                      itemCount: trabajos.length,
                      itemBuilder: (context, i) => _TarjetaTrabajo(
                        trabajo: trabajos[i],
                        puedeEditar: controller.puedeEditar,
                        onVer: trabajos[i].imagenUrl == null
                            ? null
                            : () => abrirVisorFotos(
                                  context,
                                  conFoto,
                                  conFoto.indexOf(trabajos[i].imagenUrl!),
                                ),
                        onEditar: () async {
                          final ok = await mostrarTrabajoCatalogo(
                            context,
                            controller,
                            existente: trabajos[i],
                          );
                          if (ok == true && context.mounted) {
                            mostrarAviso(context, null, 'Catálogo actualizado');
                          }
                        },
                      ),
                    );
                  },
                ),
        );
      },
    );
  }

  Widget _vacio() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(color: AppColors.verdeSuave, shape: BoxShape.circle),
              child: const Icon(Icons.photo_library_outlined, size: 36, color: AppColors.verde),
            ),
            const SizedBox(height: 14),
            const Text(
              'Aún no hay trabajos en el catálogo',
              style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textoOscuro),
            ),
            const SizedBox(height: 4),
            const Text(
              'Sube fotos de prendas que ya hiciste para que tus clientes las vean.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textoGris),
            ),
          ],
        ),
      ),
    );
  }
}

class _TarjetaTrabajo extends StatelessWidget {
  final Prenda trabajo;
  final bool puedeEditar;
  final VoidCallback? onVer;
  final VoidCallback onEditar;

  const _TarjetaTrabajo({
    required this.trabajo,
    required this.puedeEditar,
    required this.onVer,
    required this.onEditar,
  });

  @override
  Widget build(BuildContext context) {
    final descripcion = (trabajo.descripcion ?? '').trim();
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: puedeEditar ? onEditar : onVer,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  trabajo.imagenUrl == null
                      ? Container(
                          color: AppColors.verdeSuave,
                          child: const Icon(Icons.checkroom_outlined, size: 40, color: AppColors.verde),
                        )
                      : Image.network(
                          trabajo.imagenUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            color: AppColors.verdeSuave,
                            child: const Icon(Icons.broken_image_outlined, color: AppColors.textoGris),
                          ),
                        ),
                  if (onVer != null)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Material(
                        color: Colors.black45,
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: 'Ver en grande',
                          visualDensity: VisualDensity.compact,
                          onPressed: onVer,
                          icon: const Icon(Icons.zoom_out_map, size: 18, color: Colors.white),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trabajo.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textoOscuro),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    descripcion.isEmpty ? 'Sin descripción' : descripcion,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, height: 1.3, color: AppColors.textoGris),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
