import 'package:flutter/material.dart';

import '../../core/app_colors.dart';

/// Pide confirmación para quitar un chat de la lista de quien lo elimina.
/// La otra parte ([conQuien]) conserva la conversación completa.
Future<bool> confirmarEliminarChat(
  BuildContext context, {
  String? conQuien,
}) async {
  final otro = (conQuien == null || conQuien.trim().isEmpty)
      ? null
      : conQuien.trim();
  final confirmar = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Eliminar chat'),
      content: Text(
        'El chat${otro == null ? '' : ' con $otro'} y sus mensajes desaparecerán de tu lista. '
        '${otro ?? 'La otra persona'} conservará la conversación.\n\n'
        'Si llega un mensaje nuevo, el chat volverá a aparecer solo con lo nuevo.',
      ),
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
  return confirmar == true;
}

/// Hoja inferior con las acciones de un chat (abrir o eliminar). Se abre
/// con una pulsación larga sobre el chat en la lista.
void mostrarOpcionesChat(
  BuildContext context, {
  required VoidCallback onAbrir,
  required VoidCallback onEliminar,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.chat_bubble_outline),
            title: const Text('Abrir chat'),
            onTap: () {
              Navigator.pop(ctx);
              onAbrir();
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: AppColors.error),
            title: const Text(
              'Eliminar chat',
              style: TextStyle(color: AppColors.error),
            ),
            onTap: () {
              Navigator.pop(ctx);
              onEliminar();
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

/// Indicación bajo el buscador: cómo eliminar un chat.
class PistaEliminarChat extends StatelessWidget {
  const PistaEliminarChat({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(horizontal: 4),
    child: Row(
      children: [
        Icon(Icons.touch_app_outlined, size: 15, color: AppColors.textoGris),
        SizedBox(width: 6),
        Expanded(
          child: Text(
            'Mantén presionado un chat para eliminarlo',
            style: TextStyle(fontSize: 12, color: AppColors.textoGris),
          ),
        ),
      ],
    ),
  );
}
