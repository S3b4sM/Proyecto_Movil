import 'package:flutter/material.dart';
import '../../controllers/chat_controller.dart';
import '../../core/app_colors.dart';
import '../../core/formatos.dart';
import '../../models/conversacion.dart';

/// Conversación abierta: mensajes en tiempo real y caja de texto. La usan
/// el personal del taller y el cliente; [soyTaller] indica el lado.
class ChatView extends StatefulWidget {
  final Conversacion conversacion;
  final bool soyTaller;

  /// Nombre del otro participante (cliente o taller).
  final String titulo;
  final String? subtitulo;

  /// Iniciales para el avatar; si es null se muestra [icono].
  final String? iniciales;
  final IconData icono;

  /// Aviso fijo bajo la cabecera (p. ej. cliente sin cuenta).
  final String? aviso;

  /// Solo para pruebas y vistas previas.
  final ChatController? controller;

  const ChatView({
    super.key,
    required this.conversacion,
    required this.soyTaller,
    required this.titulo,
    this.subtitulo,
    this.iniciales,
    this.icono = Icons.storefront_outlined,
    this.aviso,
    this.controller,
  });

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  late final ChatController _controller;
  final _textoCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ??
        ChatController(
          conversacion: widget.conversacion,
          soyTaller: widget.soyTaller,
        );
    _controller.iniciar();
  }

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    _textoCtrl.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    final texto = _textoCtrl.text;
    if (texto.trim().isEmpty) return;
    _textoCtrl.clear();
    final error = await _controller.enviar(texto);
    if (error != null && mounted) {
      _textoCtrl.text = texto; // no perder lo escrito
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0.5,
        foregroundColor: AppColors.textoOscuro,
        titleSpacing: 0,
        title: Row(
          children: [
            _Avatar(iniciales: widget.iniciales, icono: widget.icono, radio: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.titulo,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (widget.subtitulo != null)
                    Text(
                      widget.subtitulo!,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textoGris,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          if (widget.aviso != null) _Aviso(texto: widget.aviso!),
          Expanded(
            child: ListenableBuilder(
              listenable: _controller,
              builder: (context, _) => _buildMensajes(),
            ),
          ),
          _CajaTexto(
            controller: _textoCtrl,
            chatController: _controller,
            onEnviar: _enviar,
          ),
        ],
      ),
    );
  }

  Widget _buildMensajes() {
    if (_controller.cargando) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.verde),
      );
    }
    if (_controller.error != null && _controller.mensajes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            _controller.error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textoGris),
          ),
        ),
      );
    }
    final mensajes = _controller.mensajes;
    if (mensajes.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Escribe el primer mensaje para iniciar la conversación.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textoGris),
          ),
        ),
      );
    }

    // reverse: el último mensaje queda abajo y la lista empieza ahí
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      itemCount: mensajes.length,
      itemBuilder: (context, i) {
        final indice = mensajes.length - 1 - i;
        final mensaje = mensajes[indice];
        final anterior = indice > 0 ? mensajes[indice - 1] : null;
        final nuevoDia = anterior == null ||
            !_mismoDia(anterior.createdAt, mensaje.createdAt);

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                if (nuevoDia) _SeparadorDia(fecha: mensaje.createdAt),
                _Burbuja(
                  mensaje: mensaje,
                  propio: _controller.esPropio(mensaje),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static bool _mismoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _Avatar extends StatelessWidget {
  final String? iniciales;
  final IconData icono;
  final double radio;

  const _Avatar({required this.iniciales, required this.icono, this.radio = 22});

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radio,
      backgroundColor: AppColors.verdeSuave,
      child: iniciales == null
          ? Icon(icono, color: AppColors.verde, size: radio)
          : Text(
              iniciales!,
              style: TextStyle(
                color: AppColors.verde,
                fontWeight: FontWeight.bold,
                fontSize: radio * 0.7,
              ),
            ),
    );
  }
}

class _Aviso extends StatelessWidget {
  final String texto;

  const _Aviso({required this.texto});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: const Color(0xFFFEF3C7),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 18, color: Color(0xFFB45309)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(fontSize: 12, color: Color(0xFF92400E)),
            ),
          ),
        ],
      ),
    );
  }
}

class _SeparadorDia extends StatelessWidget {
  final DateTime fecha;

  const _SeparadorDia({required this.fecha});

  @override
  Widget build(BuildContext context) {
    final ahora = DateTime.now();
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    final dia = DateTime(fecha.year, fecha.month, fecha.day);
    final diferencia = hoy.difference(dia).inDays;
    final texto = switch (diferencia) {
      0 => 'Hoy',
      1 => 'Ayer',
      _ => fechaLarga(fecha),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.borde,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          texto,
          style: const TextStyle(fontSize: 12, color: AppColors.textoGris),
        ),
      ),
    );
  }
}

class _Burbuja extends StatelessWidget {
  final Mensaje mensaje;

  /// Escrito por quien mira: a la derecha y en verde.
  final bool propio;

  const _Burbuja({required this.mensaje, required this.propio});

  @override
  Widget build(BuildContext context) {
    final colorTexto = propio ? Colors.white : AppColors.textoOscuro;

    return Align(
      alignment: propio ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
        decoration: BoxDecoration(
          color: propio ? AppColors.verde : Colors.white,
          border: propio ? null : Border.all(color: AppColors.borde),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(propio ? 18 : 4),
            bottomRight: Radius.circular(propio ? 4 : 18),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              mensaje.contenido,
              style: TextStyle(fontSize: 15, color: colorTexto, height: 1.3),
            ),
            const SizedBox(height: 2),
            Text(
              horaCorta(mensaje.createdAt),
              style: TextStyle(
                fontSize: 11,
                color: colorTexto.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CajaTexto extends StatelessWidget {
  final TextEditingController controller;
  final ChatController chatController;
  final VoidCallback onEnviar;

  const _CajaTexto({
    required this.controller,
    required this.chatController,
    required this.onEnviar,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: 2000,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => onEnviar(),
                  decoration: InputDecoration(
                    hintText: 'Escribe un mensaje',
                    counterText: '',
                    filled: true,
                    fillColor: AppColors.fondo,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              ListenableBuilder(
                listenable: chatController,
                builder: (context, _) => IconButton.filled(
                  onPressed: chatController.enviando ? null : onEnviar,
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.verde,
                    foregroundColor: Colors.white,
                    fixedSize: const Size(46, 46),
                  ),
                  icon: chatController.enviando
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 20),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
