import 'package:flutter/material.dart';
import '../../../controllers/sastre_perfil_controller.dart';
import '../../../core/app_colors.dart';
import '../../../core/formatos.dart';
import '../../../models/prenda.dart';
import '../../../shared/widgets/visor_fotos.dart';
import 'trabajo_sheet.dart';

/// Muestra un trabajo del catálogo. Si el usuario puede editarlo, ofrece
/// editar y eliminar. Devuelve un mensaje de resultado para mostrar, o
/// null si no hubo cambios.
Future<String?> mostrarTrabajoDetalle(
  BuildContext context,
  SastrePerfilController controller,
  Prenda trabajo,
) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _TrabajoDetalle(controller: controller, trabajo: trabajo),
  );
}

class _TrabajoDetalle extends StatelessWidget {
  final SastrePerfilController controller;
  final Prenda trabajo;

  const _TrabajoDetalle({required this.controller, required this.trabajo});

  Future<void> _editar(BuildContext context) async {
    final navigator = Navigator.of(context);
    final guardado =
        await mostrarTrabajoSheet(context, controller, existente: trabajo);
    if (guardado == true) navigator.pop('Trabajo actualizado');
  }

  Future<void> _eliminar(BuildContext context) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar trabajo'),
        content: Text('"${trabajo.nombre}" dejará de aparecer en el catálogo.'),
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
    final error = await controller.eliminarTrabajo(trabajo);
    if (error == null) {
      navigator.pop('Trabajo eliminado');
    } else {
      messenger.showSnackBar(
        SnackBar(content: Text(error), backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final imagen = trabajo.imagenUrl;
    final editable = controller.puedeEditar(trabajo);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: 4 / 3,
                  child: imagen == null
                      ? Container(
                          color: AppColors.verdeSuave,
                          child: const Icon(Icons.checkroom,
                              size: 64, color: AppColors.verde),
                        )
                      : GestureDetector(
                          onTap: () => abrirVisorFotos(context, [imagen], 0),
                          child: Image.network(imagen, fit: BoxFit.cover),
                        ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: IconButton.filled(
                    onPressed: () => Navigator.of(context).pop(),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: 0.45),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.close),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    trabajo.nombre,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textoOscuro,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    trabajo.precioBase > 0
                        ? 'Desde ${moneda(trabajo.precioBase)}'
                        : 'Precio a convenir',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.verde,
                    ),
                  ),
                  if (trabajo.descripcion != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      trabajo.descripcion!,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: AppColors.textoOscuro,
                      ),
                    ),
                  ],
                  if (editable) ...[
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _eliminar(context),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.error,
                              side: const BorderSide(color: AppColors.error),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Eliminar'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => _editar(context),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.verde,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Editar'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
