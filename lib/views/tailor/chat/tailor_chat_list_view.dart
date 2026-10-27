import 'package:flutter/material.dart';
import '../../../controllers/chat_list_controller.dart';
import '../../../core/app_colors.dart';
import '../../../core/formatos.dart';
import '../../../models/cliente.dart';
import '../../../models/conversacion.dart';
import 'abrir_chat.dart';

/// Pestaña Chat del sastre: conversaciones con los clientes del taller.
class TailorChatListView extends StatefulWidget {
  /// Lo crea TailorMainView para mantener el contador de no leídos.
  final ChatListController controller;

  const TailorChatListView({super.key, required this.controller});

  @override
  State<TailorChatListView> createState() => _TailorChatListViewState();
}

class _TailorChatListViewState extends State<TailorChatListView> {
  ChatListController get _controller => widget.controller;

  void _abrir(Conversacion conversacion) =>
      abrirConversacion(context, _controller, conversacion);

  Future<void> _nuevoChat() async {
    final cliente = await showModalBottomSheet<Cliente>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ElegirCliente(clientes: _controller.clientes),
    );
    if (cliente != null && mounted) {
      await abrirChatConCliente(context, _controller, cliente.id);
    }
  }

  Future<void> _eliminar(Conversacion conversacion) async {
    final nombre = _controller.clienteDe(conversacion)?.nombreCompleto;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar conversación'),
        content: Text(
          'Se borrarán todos los mensajes${nombre == null ? '' : ' con $nombre'}. '
          'Esta acción no se puede deshacer.',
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
    if (confirmar != true) return;
    final error = await _controller.eliminar(conversacion);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? 'Conversación eliminada'),
        backgroundColor: error == null ? AppColors.verde : AppColors.error,
      ),
    );
  }

  void _opciones(Conversacion conversacion) {
    showModalBottomSheet(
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
              title: const Text('Abrir conversación'),
              onTap: () {
                Navigator.pop(ctx);
                _abrir(conversacion);
              },
            ),
            if (_controller.puedeEliminar)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: AppColors.error),
                title: const Text(
                  'Eliminar conversación',
                  style: TextStyle(color: AppColors.error),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _eliminar(conversacion);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      floatingActionButton: FloatingActionButton(
        onPressed: _nuevoChat,
        tooltip: 'Nuevo chat',
        backgroundColor: AppColors.verde,
        foregroundColor: Colors.white,
        child: const Icon(Icons.edit_outlined),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => Column(
            children: [
              _Cabecera(controller: _controller),
              Expanded(child: _buildLista()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLista() {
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

    final visibles = _controller.visibles;
    if (_controller.conversaciones.isEmpty) {
      return _Vacio(
        icono: Icons.forum_outlined,
        texto: 'Aún no tienes conversaciones.\n'
            'Escríbele a un cliente para coordinar pruebas y entregas.',
        accion: 'Nuevo chat',
        onAccion: _nuevoChat,
      );
    }
    if (visibles.isEmpty) {
      return const _Vacio(
        icono: Icons.search_off,
        texto: 'Ninguna conversación coincide con la búsqueda.',
      );
    }

    final ahora = DateTime.now();
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      itemCount: visibles.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final conversacion = visibles[i];
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: _ConversacionTile(
              conversacion: conversacion,
              cliente: _controller.clienteDe(conversacion),
              ahora: ahora,
              onTap: () => _abrir(conversacion),
              onLongPress: () => _opciones(conversacion),
            ),
          ),
        );
      },
    );
  }
}

class _Cabecera extends StatelessWidget {
  final ChatListController controller;

  const _Cabecera({required this.controller});

  @override
  Widget build(BuildContext context) {
    final noLeidos = controller.totalNoLeidos;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Mensajes',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textoOscuro,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                noLeidos == 0
                    ? 'Estás al día'
                    : noLeidos == 1
                        ? '1 mensaje sin leer'
                        : '$noLeidos mensajes sin leer',
                style: const TextStyle(fontSize: 14, color: AppColors.textoGris),
              ),
              const SizedBox(height: 16),
              TextField(
                onChanged: controller.buscar,
                decoration: InputDecoration(
                  hintText: 'Buscar cliente',
                  hintStyle: const TextStyle(color: AppColors.textoGris),
                  prefixIcon:
                      const Icon(Icons.search, color: AppColors.textoGris),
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
            ],
          ),
        ),
      ),
    );
  }
}

class _ConversacionTile extends StatelessWidget {
  final Conversacion conversacion;
  final Cliente? cliente;
  final DateTime ahora;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _ConversacionTile({
    required this.conversacion,
    required this.cliente,
    required this.ahora,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final noLeidos = conversacion.noLeidosTaller;
    final destacado = noLeidos > 0;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borde),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.verdeSuave,
                child: Text(
                  cliente?.iniciales ?? '?',
                  style: const TextStyle(
                    color: AppColors.verde,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            cliente?.nombreCompleto ?? 'Cliente',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight:
                                  destacado ? FontWeight.bold : FontWeight.w600,
                              color: AppColors.textoOscuro,
                            ),
                          ),
                        ),
                        Text(
                          fechaChat(conversacion.actividad, ahora),
                          style: TextStyle(
                            fontSize: 12,
                            color: destacado
                                ? AppColors.verde
                                : AppColors.textoGris,
                            fontWeight:
                                destacado ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversacion.ultimoMensaje ?? 'Sin mensajes todavía',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: destacado
                                  ? AppColors.textoOscuro
                                  : AppColors.textoGris,
                              fontStyle: conversacion.ultimoMensaje == null
                                  ? FontStyle.italic
                                  : FontStyle.normal,
                            ),
                          ),
                        ),
                        if (destacado) ...[
                          const SizedBox(width: 8),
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
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hoja para elegir con qué cliente iniciar (o retomar) un chat.
class _ElegirCliente extends StatefulWidget {
  final List<Cliente> clientes;

  const _ElegirCliente({required this.clientes});

  @override
  State<_ElegirCliente> createState() => _ElegirClienteState();
}

class _ElegirClienteState extends State<_ElegirCliente> {
  String _busqueda = '';

  @override
  Widget build(BuildContext context) {
    final texto = _busqueda.trim().toLowerCase();
    final filtrados = widget.clientes
        .where((c) => c.nombreCompleto.toLowerCase().contains(texto))
        .toList();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Nuevo chat',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textoOscuro,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              autofocus: false,
              onChanged: (v) => setState(() => _busqueda = v),
              decoration: InputDecoration(
                hintText: 'Buscar cliente',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: AppColors.fondo,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (widget.clientes.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'Aún no tienes clientes. Regístralos en la pestaña Clientes.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textoGris),
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 16),
                itemCount: filtrados.length,
                itemBuilder: (context, i) {
                  final c = filtrados[i];
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.verdeSuave,
                      child: Text(
                        c.iniciales,
                        style: const TextStyle(
                          color: AppColors.verde,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    title: Text(c.nombreCompleto),
                    subtitle: Text(
                      c.tieneCuenta ? 'Usa la app' : 'Sin cuenta en la app',
                      style: const TextStyle(fontSize: 12),
                    ),
                    onTap: () => Navigator.pop(context, c),
                  );
                },
              ),
            ),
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
