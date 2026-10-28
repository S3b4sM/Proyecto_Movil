import 'package:flutter/material.dart';
import '../../../controllers/chat_list_controller.dart';
import '../../../core/app_colors.dart';
import '../../../models/conversacion.dart';
import '../../chat/chat_view.dart';

/// Abre la conversación del taller con un cliente (lado del taller).
void abrirConversacion(
  BuildContext context,
  ChatListController listController,
  Conversacion conversacion,
) {
  final cliente = listController.clienteDe(conversacion);
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ChatView(
        conversacion: conversacion,
        soyTaller: true,
        titulo: cliente?.nombreCompleto ?? 'Cliente',
        subtitulo: cliente?.telefono ?? cliente?.email ?? 'Cliente del taller',
        iniciales: cliente?.iniciales ?? '?',
        aviso: cliente != null && !cliente.tieneCuenta
            ? 'Este cliente aún no tiene cuenta en la app. Verá los mensajes '
                'cuando se registre con su correo.'
            : null,
      ),
    ),
  );
}

/// Abre (o crea) el chat con un cliente y navega a él. Muestra el error
/// si no se pudo.
Future<void> abrirChatConCliente(
  BuildContext context,
  ChatListController listController,
  String clienteId,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final resultado = await listController.abrirConCliente(clienteId);
  final conversacion = resultado.conversacion;
  if (conversacion == null) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(resultado.error ?? 'No se pudo abrir el chat.'),
        backgroundColor: AppColors.error,
      ),
    );
    return;
  }
  if (context.mounted) abrirConversacion(context, listController, conversacion);
}
