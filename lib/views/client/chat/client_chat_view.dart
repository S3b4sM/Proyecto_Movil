import 'package:flutter/material.dart';

import '../../../core/app_colors.dart';
import '../widgets/order_detail_sheet.dart';
import 'chat_conversation_view.dart';
import 'chat_store.dart';

/// Vista de Mensajes / Chat del Cliente: Lista de conversaciones con talleres y sastrerías.
class ClientChatView extends StatefulWidget {
  const ClientChatView({super.key});

  @override
  State<ClientChatView> createState() => _ClientChatViewState();
}

class _ClientChatViewState extends State<ClientChatView> {
  final ChatStore _store = ChatStore.instance;
  final TextEditingController _busquedaController = TextEditingController();
  String _busqueda = '';
  bool _soloNoLeidos = false;

  @override
  void dispose() {
    _busquedaController.dispose();
    super.dispose();
  }

  void _abrirConversacion(Conversacion c) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatConversationView(conversacionId: c.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgColor,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _store,
          builder: (context, _) {
            final noLeidos = _store.totalNoLeidos;
            final filtradas = _store.conversaciones.where((c) {
              if (_soloNoLeidos && c.noLeidos == 0) return false;
              if (_busqueda.isEmpty) return true;
              final q = _busqueda.toLowerCase();
              return c.taller.toLowerCase().contains(q) ||
                  (c.ultimo?.vistaPrevia.toLowerCase().contains(q) ?? false);
            }).toList();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ==========================================
                // ENCABEZADO, BUSCADOR Y FILTROS
                // ==========================================
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Mensajes',
                        style: TextStyle(
                          fontFamily: 'Georgia',
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        noLeidos == 0
                            ? 'Estás al día con tus sastres'
                            : '$noLeidos ${noLeidos == 1 ? 'mensaje sin leer' : 'mensajes sin leer'}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textGrey,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _busquedaController,
                        onChanged: (v) => setState(() => _busqueda = v.trim()),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Buscar taller o mensaje',
                          hintStyle: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textGrey,
                          ),
                          prefixIcon: const Icon(
                            Icons.search,
                            color: AppColors.textGrey,
                          ),
                          suffixIcon: _busqueda.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(
                                    Icons.close,
                                    size: 18,
                                    color: AppColors.textGrey,
                                  ),
                                  onPressed: () {
                                    _busquedaController.clear();
                                    setState(() => _busqueda = '');
                                  },
                                ),
                          filled: true,
                          fillColor: Colors.white,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: AppColors.borderColor,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: AppColors.borderColor,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: AppColors.primaryGreen,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _filtro(
                            'Todos',
                            !_soloNoLeidos,
                            () => setState(() => _soloNoLeidos = false),
                          ),
                          const SizedBox(width: 8),
                          _filtro(
                            noLeidos > 0
                                ? 'No leídos ($noLeidos)'
                                : 'No leídos',
                            _soloNoLeidos,
                            () => setState(() => _soloNoLeidos = true),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // ==========================================
                // LISTA DE CONVERSACIONES
                // ==========================================
                Expanded(
                  child: filtradas.isEmpty
                      ? _buildVacio()
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                          itemCount: filtradas.length,
                          separatorBuilder: (_, _) => const Padding(
                            padding: EdgeInsets.only(left: 76, right: 8),
                            child: Divider(
                              height: 1,
                              color: AppColors.borderColor,
                            ),
                          ),
                          itemBuilder: (context, i) =>
                              _buildConversacion(filtradas[i]),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _filtro(String texto, bool activo, VoidCallback onTap) {
    return Material(
      color: activo ? AppColors.primaryGreen : Colors.white,
      shape: StadiumBorder(
        side: BorderSide(
          color: activo ? AppColors.primaryGreen : AppColors.borderColor,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            texto,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: activo ? Colors.white : AppColors.textGrey,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildConversacion(Conversacion c) {
    final ultimo = c.ultimo;
    final noLeidos = c.noLeidos;
    final tieneNoLeidos = noLeidos > 0;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _abrirConversacion(c),
      onLongPress: () => _mostrarOpciones(c),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Row(
          children: [
            TallerAvatar(nombre: c.taller, enLinea: c.enLinea),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          c.taller,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: tieneNoLeidos
                                ? FontWeight.bold
                                : FontWeight.w600,
                            color: AppColors.textDark,
                          ),
                        ),
                      ),
                      if (c.fijada) ...[
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.push_pin,
                          size: 13,
                          color: AppColors.textGrey,
                        ),
                      ],
                      const SizedBox(width: 8),
                      if (ultimo != null)
                        Text(
                          ChatFormat.lista(ultimo.fecha),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: tieneNoLeidos
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: tieneNoLeidos
                                ? AppColors.primaryGreen
                                : AppColors.textGrey,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(child: _vistaPrevia(c)),
                      if (tieneNoLeidos) ...[
                        const SizedBox(width: 8),
                        Container(
                          constraints: const BoxConstraints(minWidth: 20),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryGreen,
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
                  if (c.pedido != null) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 12,
                          color: AppColors.estado(
                            c.pedido!['estado'] as String,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '${c.pedido!['prenda']} · ${c.pedido!['estado']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.estado(
                                c.pedido!['estado'] as String,
                              ),
                            ),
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

  Widget _vistaPrevia(Conversacion c) {
    if (c.escribiendo) {
      return const Text(
        'Escribiendo…',
        style: TextStyle(
          fontSize: 13,
          fontStyle: FontStyle.italic,
          color: AppColors.accentGreen,
        ),
      );
    }

    final ultimo = c.ultimo;
    if (ultimo == null) return const SizedBox.shrink();

    return Row(
      children: [
        if (ultimo.deMi) ...[
          Icon(
            ultimo.leido ? Icons.done_all : Icons.done,
            size: 15,
            color: ultimo.leido ? AppColors.accentGreen : AppColors.textGrey,
          ),
          const SizedBox(width: 4),
        ],
        Expanded(
          child: Text(
            ultimo.deMi ? 'Tú: ${ultimo.vistaPrevia}' : ultimo.vistaPrevia,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              color: c.noLeidos > 0 ? AppColors.textDark : AppColors.textGrey,
              fontWeight: c.noLeidos > 0 ? FontWeight.w500 : FontWeight.normal,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVacio() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(
                color: AppColors.lightGreen,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.chat_bubble_outline,
                size: 34,
                color: AppColors.primaryGreen,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _busqueda.isNotEmpty
                  ? 'Sin resultados para "$_busqueda"'
                  : _soloNoLeidos
                  ? 'No tienes mensajes sin leer'
                  : 'Aún no tienes conversaciones',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Opciones al mantener presionada una conversación
  void _mostrarOpciones(Conversacion c) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        Widget opcion(IconData icono, String texto, VoidCallback onTap) {
          return ListTile(
            leading: Icon(icono, color: AppColors.primaryGreen),
            title: Text(
              texto,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textDark,
              ),
            ),
            onTap: () {
              Navigator.pop(sheetContext);
              onTap();
            },
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SheetHandle(),
                Text(
                  c.taller,
                  style: const TextStyle(
                    fontFamily: 'Georgia',
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                opcion(
                  c.fijada ? Icons.push_pin_outlined : Icons.push_pin,
                  c.fijada ? 'Desfijar conversación' : 'Fijar arriba',
                  () => _store.alternarFijada(c),
                ),
                if (c.noLeidos > 0)
                  opcion(
                    Icons.mark_chat_read_outlined,
                    'Marcar como leída',
                    () => _store.marcarLeida(c),
                  )
                else
                  opcion(
                    Icons.mark_chat_unread_outlined,
                    'Marcar como no leída',
                    () => _store.marcarNoLeida(c),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
