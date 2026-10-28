import 'package:flutter/material.dart';
import '../../../controllers/client_chat_list_controller.dart';
import '../../../core/app_colors.dart';
import '../../../core/formatos.dart';
import '../../../models/cliente.dart';
import '../../../models/conversacion.dart';
import '../../chat/chat_view.dart';

/// Vista de Mensajes del Cliente: conversaciones con los talleres que lo
/// atienden.
class ClientChatView extends StatefulWidget {
  /// Lo crea ClientMainView para mantener el contador de no leídos.
  final ClientChatListController controller;

  const ClientChatView({super.key, required this.controller});

  @override
  State<ClientChatView> createState() => _ClientChatViewState();
}

class _ClientChatViewState extends State<ClientChatView> {
  ClientChatListController get _controller => widget.controller;

  void _abrir(Conversacion conversacion) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatView(
          conversacion: conversacion,
          soyTaller: false, // <-- IMPORTANTE
          titulo: _controller.nombreTaller(conversacion),
          subtitulo: 'Taller',
          iniciales: _controller.nombreTaller(conversacion).isNotEmpty 
              ? _controller.nombreTaller(conversacion).substring(0, 1).toUpperCase() 
              : 'T',
        ),
      ),
    );
  }

  Future<void> _nuevoChat() async {
    final registro = await showModalBottomSheet<Cliente>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _ElegirTaller(registros: _controller.talleresSinChat),
    );
    if (registro == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final resultado = await _controller.abrirConTaller(registro);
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
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatView(
          conversacion: conversacion,
          soyTaller: false, // <-- IMPORTANTE
          titulo: registro.tallerNombre ?? 'Taller',
          subtitulo: 'Taller',
          iniciales: (registro.tallerNombre != null && registro.tallerNombre!.isNotEmpty)
              ? registro.tallerNombre!.substring(0, 1).toUpperCase()
              : 'T',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        title: const Text(
          'Mensajes',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontWeight: FontWeight.bold,
            color: AppColors.textoOscuro,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      floatingActionButton: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => _controller.talleresSinChat.isEmpty
            ? const SizedBox.shrink()
            : FloatingActionButton(
                onPressed: _nuevoChat,
                tooltip: 'Escribir a un taller',
                backgroundColor: AppColors.verde,
                foregroundColor: Colors.white,
                child: const Icon(Icons.edit_outlined),
              ),
      ),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => _buildCuerpo(),
      ),
    );
  }

  Widget _buildCuerpo() {
    if (_controller.cargando && _controller.conversaciones.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.verde),
      );
    }
    if (_controller.error != null && _controller.conversaciones.isEmpty) {
      return _Vacio(
        icono: Icons.cloud_off,
        texto: _controller.error!,
        accion: 'Reintentar',
        onAccion: _controller.iniciar,
      );
    }
    if (_controller.registros.isEmpty) {
      return const _Vacio(
        icono: Icons.storefront_outlined,
        texto: 'Aún no estás registrado en ningún taller.\n'
            'Cuando un taller te registre con tu correo, podrás escribirle '
            'desde aquí.',
      );
    }
    if (_controller.conversaciones.isEmpty) {
      return _Vacio(
        icono: Icons.forum_outlined,
        texto: 'No tienes conversaciones todavía.\n'
            'Escríbele a tu taller para coordinar pruebas y entregas.',
        accion: 'Escribir a un taller',
        onAccion: _nuevoChat,
      );
    }

    final visibles = _controller.visibles;
    final ahora = DateTime.now();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            onChanged: _controller.buscar,
            decoration: InputDecoration(
              hintText: 'Buscar taller',
              hintStyle: const TextStyle(color: AppColors.textoGris),
              prefixIcon: const Icon(Icons.search, color: AppColors.textoGris),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.borde),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.verde),
              ),
            ),
          ),
        ),
        Expanded(
          child: visibles.isEmpty
              ? const _Vacio(
                  icono: Icons.search_off,
                  texto: 'Ningún taller coincide con la búsqueda.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: visibles.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => _ConversacionTile(
                    conversacion: visibles[i],
                    nombreTaller: _controller.nombreTaller(visibles[i]),
                    ahora: ahora,
                    onTap: () => _abrir(visibles[i]),
                  ),
                ),
        ),
      ],
    );
  }
}

class _ConversacionTile extends StatelessWidget {
  final Conversacion conversacion;
  final String nombreTaller;
  final DateTime ahora;
  final VoidCallback onTap;

  const _ConversacionTile({
    required this.conversacion,
    required this.nombreTaller,
    required this.ahora,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final noLeidos = conversacion.noLeidosCliente;
    final destacado = noLeidos > 0;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.verde.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.verde.withValues(alpha: 0.15),
                    width: 1.5,
                  ),
                ),
                child: const Icon(
                  Icons.storefront_outlined,
                  color: AppColors.verde,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nombreTaller,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight:
                            destacado ? FontWeight.bold : FontWeight.w600,
                        color: AppColors.textoOscuro,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      conversacion.ultimoMensaje ?? 'Sin mensajes todavía',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: destacado
                            ? AppColors.textoOscuro
                            : AppColors.textoGris,
                        fontWeight:
                            destacado ? FontWeight.w500 : FontWeight.normal,
                        fontStyle: conversacion.ultimoMensaje == null
                            ? FontStyle.italic
                            : FontStyle.normal,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    fechaChat(conversacion.actividad, ahora),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: destacado ? FontWeight.bold : FontWeight.normal,
                      color: destacado ? AppColors.verde : AppColors.textoGris,
                    ),
                  ),
                  const SizedBox(height: 5),
                  if (destacado)
                    Container(
                      constraints: const BoxConstraints(minWidth: 20),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.verde,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$noLeidos',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 16),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hoja para elegir a qué taller escribir.
class _ElegirTaller extends StatelessWidget {
  final List<Cliente> registros;

  const _ElegirTaller({required this.registros});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Text(
              'Escribir a un taller',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textoOscuro,
              ),
            ),
          ),
          for (final r in registros)
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppColors.verdeSuave,
                child: Icon(Icons.storefront_outlined, color: AppColors.verde),
              ),
              title: Text(r.tallerNombre ?? 'Taller'),
              onTap: () => Navigator.pop(context, r),
            ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _Vacio extends StatelessWidget {
  final IconData icono;
  final String texto;
  final String? accion;
  final VoidCallback? onAccion;

  const _Vacio({
    required this.icono,
    required this.texto,
    this.accion,
    this.onAccion,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: AppColors.verdeSuave,
                shape: BoxShape.circle,
              ),
              child: Icon(icono, color: AppColors.verde, size: 30),
            ),
            const SizedBox(height: 16),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textoGris, height: 1.4),
            ),
            if (accion != null) ...[
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onAccion,
                style: FilledButton.styleFrom(backgroundColor: AppColors.verde),
                child: Text(accion!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
