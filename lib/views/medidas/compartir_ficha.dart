import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../core/app_error.dart';
import '../../models/cliente.dart';
import '../../models/conversacion.dart';
import '../../models/ficha_medidas.dart';
import '../../services/chat_service.dart';
import '../../services/cliente_service.dart';

/// El cliente comparte una de sus fichas con un taller: el taller recibe
/// una copia en el chat (como al enviarla desde la conversación). Si el
/// cliente está en varios talleres, elige a cuál.
Future<void> compartirFichaConTaller(
  BuildContext context,
  FichaMedidas ficha, {
  ClienteService? clienteService,
  ChatService? chatService,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  void aviso(String texto, {bool error = false}) => messenger.showSnackBar(SnackBar(
        content: Text(texto),
        backgroundColor: error ? AppColors.error : AppColors.verde,
      ));

  if (ficha.datos.isEmpty) {
    aviso('Esta ficha aún no tiene medidas para compartir.', error: true);
    return;
  }

  final List<Cliente> registros;
  try {
    registros = await (clienteService ?? ClienteService()).obtenerMisRegistros();
  } catch (e) {
    aviso(mensajeDeError(e), error: true);
    return;
  }
  if (registros.isEmpty) {
    aviso('Aún no estás en ningún taller. Búscalo en el Mapa y escríbele primero.', error: true);
    return;
  }
  if (!context.mounted) return;

  final registro = registros.length == 1
      ? await _confirmar(context, ficha, registros.single)
      : await _elegirTaller(context, ficha, registros);
  if (registro == null) return;

  final chat = chatService ?? ChatService();
  final taller = registro.tallerNombre ?? 'tu taller';
  try {
    final conversacion = await chat.obtenerOCrearConversacion(
      tallerId: registro.tallerId,
      clienteId: registro.id,
    );
    final total = ficha.datos.length;
    await chat.enviarMedidas(
      conversacionId: conversacion.id,
      tallerId: registro.tallerId,
      medidas: MedidasEnviadas(fichaId: ficha.id, nombre: ficha.nombre, genero: ficha.genero, datos: ficha.datos),
      texto: '📏 Te envié mis medidas: ${ficha.nombre} ($total ${total == 1 ? 'medida' : 'medidas'}).',
    );
    aviso('Le compartiste "${ficha.nombre}" a $taller. La verá en el chat.');
  } catch (e) {
    aviso('No se pudo compartir: ${mensajeDeError(e)}', error: true);
  }
}

/// Un solo taller: se confirma antes de enviar.
Future<Cliente?> _confirmar(BuildContext context, FichaMedidas ficha, Cliente registro) async {
  final taller = registro.tallerNombre ?? 'tu taller';
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Compartir medidas'),
      content: Text('$taller recibirá una copia de "${ficha.nombre}" en el chat.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: FilledButton.styleFrom(backgroundColor: AppColors.verde),
          child: const Text('Compartir'),
        ),
      ],
    ),
  );
  return ok == true ? registro : null;
}

/// Varios talleres: el cliente elige a cuál compartir.
Future<Cliente?> _elegirTaller(BuildContext context, FichaMedidas ficha, List<Cliente> registros) {
  final ordenados = [...registros]
    ..sort((a, b) => (a.tallerNombre ?? '').compareTo(b.tallerNombre ?? ''));
  return showModalBottomSheet<Cliente>(
    context: context,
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
              'Compartir con un taller',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textoOscuro),
            ),
            const SizedBox(height: 4),
            Text(
              'El taller recibe una copia de "${ficha.nombre}" en el chat.',
              style: const TextStyle(color: AppColors.textoGris),
            ),
            const SizedBox(height: 14),
            for (final r in ordenados)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: AppColors.fondo,
                  borderRadius: BorderRadius.circular(14),
                  child: ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.verdeSuave,
                      child: Icon(Icons.storefront_outlined, color: AppColors.verde),
                    ),
                    title: Text(r.tallerNombre ?? 'Taller', style: const TextStyle(fontWeight: FontWeight.w600)),
                    trailing: const Icon(Icons.send_rounded, color: AppColors.verde),
                    onTap: () => Navigator.pop(ctx, r),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
