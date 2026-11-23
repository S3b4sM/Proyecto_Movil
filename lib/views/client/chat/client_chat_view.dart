import 'dart:async';

import 'package:flutter/material.dart';
import '../../../controllers/client_chat_list_controller.dart';
import '../../../core/app_colors.dart';
import '../../../core/formatos.dart';
import '../../../models/cliente.dart';
import '../../../models/conversacion.dart';
import '../../chat/chat_view.dart';
import '../../chat/eliminar_chat.dart';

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

  Future<void> _eliminar(Conversacion conversacion) async {
    final nombre = _controller.nombreTaller(conversacion);
    if (!await confirmarEliminarChat(context, conQuien: nombre)) return;
    final error = await _controller.eliminar(conversacion);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? 'Chat eliminado'),
        backgroundColor: error == null ? AppColors.verde : AppColors.error,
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

  // Refresca las horas relativas ("Ayer", "12:08 p. m.") aunque no lleguen mensajes
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    _reloj = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        toolbarHeight: 68,
        title: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            final noLeidos = _controller.totalNoLeidos;
            return Column(
              children: [
                const Text(
                  'Mensajes',
                  style: TextStyle(
                    fontFamily: 'Cormorant',
                    fontWeight: FontWeight.bold,
                    color: AppColors.textoOscuro,
                    fontSize: 21,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  noLeidos == 0
                      ? 'Estás al día con tus talleres'
                      : '$noLeidos ${noLeidos == 1 ? 'mensaje sin leer' : 'mensajes sin leer'}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: noLeidos == 0 ? FontWeight.normal : FontWeight.w600,
                    color: noLeidos == 0 ? AppColors.textoGris : AppColors.verde,
                  ),
                ),
              ],
            );
          },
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
    if (!_controller.hayChats) {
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
                  itemCount: visibles.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    if (i == 0) return const PistaEliminarChat();
                    final conversacion = visibles[i - 1];
                    return _ConversacionTile(
                      conversacion: conversacion,
                      nombreTaller: _controller.nombreTaller(conversacion),
                      ahora: ahora,
                      onTap: () => _abrir(conversacion),
                      onLongPress: () => mostrarOpcionesChat(
                        context,
                        onAbrir: () => _abrir(conversacion),
                        onEliminar: () => _eliminar(conversacion),
                      ),
                    );
                  },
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
  final VoidCallback onLongPress;

  const _ConversacionTile({
    required this.conversacion,
    required this.nombreTaller,
    required this.ahora,
    required this.onTap,
    required this.onLongPress,
  });

  static String _iniciales(String nombre) {
    final partes = nombre.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (partes.isEmpty) return 'T';
    if (partes.length == 1) return partes.first[0].toUpperCase();
    return (partes[0][0] + partes[1][0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final noLeidos = conversacion.noLeidosCliente;
    final destacado = noLeidos > 0;
    final ultimo = conversacion.ultimoMensaje;
    final esFoto = ultimo == Mensaje.textoFoto;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: destacado ? const Color(0xFFEEF0E6) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        // Orilla resaltada en verde, más intensa si hay mensajes sin leer
        border: Border.all(
          color: destacado
              ? AppColors.verde.withValues(alpha: 0.75)
              : AppColors.verde.withValues(alpha: 0.22),
          width: destacado ? 1.6 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.verde.withValues(alpha: destacado ? 0.12 : 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [AppColors.primaryGreen, AppColors.accentGreen],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(color: AppColors.gold, width: 2),
                      ),
                      child: Center(
                        child: Text(
                          _iniciales(nombreTaller),
                          style: const TextStyle(
                            fontFamily: 'Cormorant',
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.borde),
                        ),
                        child: const Icon(Icons.content_cut, size: 11, color: AppColors.verde),
                      ),
                    ),
                  ],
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
                          fontFamily: 'Cormorant',
                          fontSize: 16,
                          fontWeight: destacado ? FontWeight.bold : FontWeight.w600,
                          color: AppColors.textoOscuro,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (esFoto) ...[
                            Icon(Icons.photo_camera_outlined,
                                size: 15, color: destacado ? AppColors.verde : AppColors.textoGris),
                            const SizedBox(width: 4),
                          ],
                          Expanded(
                            child: Text(
                              esFoto ? 'Foto' : (ultimo ?? 'Sin mensajes todavía'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: destacado ? AppColors.textoOscuro : AppColors.textoGris,
                                fontWeight: destacado ? FontWeight.w600 : FontWeight.normal,
                                fontStyle: ultimo == null ? FontStyle.italic : FontStyle.normal,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      horaLista(conversacion.actividad, ahora),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: destacado ? FontWeight.bold : FontWeight.normal,
                        color: destacado ? AppColors.verde : AppColors.textoGris,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (destacado)
                      Container(
                        constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.verde,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Text(
                          noLeidos > 99 ? '99+' : '$noLeidos',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      )
                    else
                      const SizedBox(height: 22),
                  ],
                ),
              ],
            ),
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
