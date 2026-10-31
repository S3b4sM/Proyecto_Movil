import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/app_colors.dart';
import '../../core/app_error.dart';
import '../../core/catalogo_medidas.dart';
import '../../core/formatos.dart';
import '../../core/imagenes.dart';
import '../../models/conversacion.dart';
import '../../services/chat_service.dart';
import '../../shared/widgets/visor_fotos.dart';
import '../medidas/fichas_medidas_view.dart';

/// Conversación entre un taller y un cliente, en tiempo real. La usan los
/// dos lados: [soyTaller] decide qué mensajes son "míos". Permite enviar
/// texto y fotos desde los archivos del dispositivo.
class ChatView extends StatefulWidget {
  final Conversacion conversacion;
  final bool soyTaller;
  final String titulo;
  final String subtitulo;
  final String iniciales;
  final String? aviso;

  const ChatView({
    super.key,
    required this.conversacion,
    required this.soyTaller,
    required this.titulo,
    required this.subtitulo,
    required this.iniciales,
    this.aviso,
  });

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final ChatService _chatService = ChatService();
  final TextEditingController _mensajeController = TextEditingController();
  final FocusNode _foco = FocusNode();
  late final Stream<List<Mensaje>> _mensajes =
      _chatService.escucharMensajes(widget.conversacion.id);

  bool _enviando = false;
  bool _hayTexto = false;
  int _ultimoTotal = -1;

  @override
  void initState() {
    super.initState();
    _marcarLeida();
    _mensajeController.addListener(() {
      final hay = _mensajeController.text.trim().isNotEmpty;
      if (hay != _hayTexto) setState(() => _hayTexto = hay);
    });
  }

  @override
  void dispose() {
    _mensajeController.dispose();
    _foco.dispose();
    super.dispose();
  }

  /// Pone en cero los no leídos de este lado de la conversación
  Future<void> _marcarLeida() async {
    try {
      await _chatService.marcarLeida(widget.conversacion.id);
    } catch (e) {
      debugPrint('No se pudo marcar la conversación como leída: $e');
    }
  }

  bool _esMio(Mensaje m) => widget.soyTaller ? m.deTaller : !m.deTaller;

  void _error(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('No se pudo enviar: ${mensajeDeError(e)}'), backgroundColor: AppColors.error),
    );
  }

  Future<void> _enviarTexto() async {
    final texto = _mensajeController.text.trim();
    if (texto.isEmpty || _enviando) return;
    setState(() => _enviando = true);
    _mensajeController.clear();
    try {
      // El servidor completa autor, lado, hora y contadores de no leídos
      await _chatService.enviarMensaje(
        conversacionId: widget.conversacion.id,
        tallerId: widget.conversacion.tallerId,
        contenido: texto,
      );
    } catch (e) {
      _mensajeController.text = texto;
      _error(e);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  /// El taller elige medidas y se las pide al cliente con un mensaje que
  /// tiene el botón "Medirme ahora".
  Future<void> _pedirMedidas() async {
    final claves = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => const _HojaPedirMedidas(),
    );
    if (claves == null || claves.isEmpty || !mounted) return;
    final nombres = claves.map((c) => MeasuresCatalog.etiqueta(c) ?? c).join(', ');
    setState(() => _enviando = true);
    try {
      await _chatService.pedirMedidas(
        conversacionId: widget.conversacion.id,
        tallerId: widget.conversacion.tallerId,
        claves: claves,
        texto: '📏 Por favor tómate estas medidas: $nombres.',
      );
    } catch (e) {
      _error(e);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  /// El cliente abre su ficha con las medidas pedidas y, si guarda, avisa
  /// al taller.
  Future<void> _medirPedidas(List<String> claves) async {
    final guardo = await abrirMedidasPedidas(context, claves);
    if (!guardo || !mounted) return;
    final nombres = claves.map((c) => MeasuresCatalog.etiqueta(c) ?? c).join(', ');
    try {
      await _chatService.enviarMensaje(
        conversacionId: widget.conversacion.id,
        tallerId: widget.conversacion.tallerId,
        contenido: '✅ Ya actualicé mis medidas: $nombres.',
      );
    } catch (e) {
      _error(e);
    }
  }

  /// Elige una foto de los archivos, muestra la vista previa con una
  /// descripción opcional y la envía.
  Future<void> _enviarFoto() async {
    final imagen = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1600,
    );
    if (imagen == null || !mounted) return;
    final bytes = await imagen.readAsBytes();
    if (!mounted) return;

    final descripcion = TextEditingController(text: _mensajeController.text.trim());
    final enviar = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.5),
                  child: Image.memory(bytes, fit: BoxFit.contain),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descripcion,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: 'Agrega una descripción (opcional)',
                  filled: true,
                  fillColor: AppColors.mutedBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.send_rounded),
                label: const Text('Enviar foto', style: TextStyle(fontWeight: FontWeight.bold)),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.verde,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final texto = descripcion.text;
    descripcion.dispose();
    if (enviar != true || !mounted) return;

    setState(() => _enviando = true);
    try {
      await _chatService.enviarFoto(
        conversacionId: widget.conversacion.id,
        tallerId: widget.conversacion.tallerId,
        bytes: bytes,
        extension: extensionDe(imagen.name),
        texto: texto,
      );
      if (texto.trim() == _mensajeController.text.trim()) _mensajeController.clear();
    } catch (e) {
      _error(e);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  // ==========================================
  // BUILD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F6F3),
      appBar: _buildAppBar(),
      body: Column(
        children: [
          if (widget.aviso != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              color: AppColors.warningLight,
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: AppColors.warning, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(widget.aviso!, style: const TextStyle(color: AppColors.warning, fontSize: 12)),
                  ),
                ],
              ),
            ),
          Expanded(
            child: Stack(
              children: [
                const Positioned.fill(child: CustomPaint(painter: _MarcaDeAgua())),
                StreamBuilder<List<Mensaje>>(
                  stream: _mensajes,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(child: Text(mensajeDeError(snapshot.error!)));
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator(color: AppColors.verde));
                    }
                    final mensajes = snapshot.data!;
                    // Llegó algo nuevo con la conversación abierta: queda leído
                    if (mensajes.length != _ultimoTotal) {
                      _ultimoTotal = mensajes.length;
                      if (mensajes.isNotEmpty && !_esMio(mensajes.last)) _marcarLeida();
                    }
                    if (mensajes.isEmpty) return _buildVacio();
                    return _buildLista(mensajes);
                  },
                ),
              ],
            ),
          ),
          _buildEntrada(),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      foregroundColor: Colors.white,
      elevation: 0,
      titleSpacing: 0,
      toolbarHeight: 64,
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primaryGreen, AppColors.accentGreen],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
      ),
      title: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.15),
              border: Border.all(color: AppColors.gold, width: 2),
            ),
            child: Center(
              child: Text(
                widget.iniciales,
                style: const TextStyle(
                  fontFamily: 'Georgia',
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(widget.soyTaller ? Icons.person_outline : Icons.content_cut,
                        size: 12, color: AppColors.gold),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        widget.subtitulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVacio() {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(32),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.verde.withValues(alpha: 0.15)),
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.forum_outlined, size: 36, color: AppColors.verde),
            SizedBox(height: 10),
            Text('Aún no hay mensajes', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textoOscuro)),
            SizedBox(height: 4),
            Text(
              'Escribe para coordinar medidas, pruebas y entregas.\nTambién puedes enviar fotos 📷',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textoGris, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }

  /// Lista de abajo hacia arriba con separadores de día
  Widget _buildLista(List<Mensaje> mensajes) {
    final ahora = DateTime.now();
    final items = <Widget>[];
    for (var i = mensajes.length - 1; i >= 0; i--) {
      final m = mensajes[i];
      final anterior = i > 0 ? mensajes[i - 1] : null;
      final siguiente = i + 1 < mensajes.length ? mensajes[i + 1] : null;
      final ultimoDelGrupo = siguiente == null ||
          _esMio(siguiente) != _esMio(m) ||
          !_mismoDia(siguiente.createdAt, m.createdAt);
      items.add(_Burbuja(
        mensaje: m,
        esMio: _esMio(m),
        conCola: ultimoDelGrupo,
        onMedir: m.medidasPedidas == null || widget.soyTaller ? null : () => _medirPedidas(m.medidasPedidas!),
        onVerFoto: m.imagenUrl == null
            ? null
            : () {
                final fotos = [for (final x in mensajes) if (x.imagenUrl != null) x.imagenUrl!];
                abrirVisorFotos(context, fotos, fotos.indexOf(m.imagenUrl!));
              },
      ));
      if (anterior == null || !_mismoDia(anterior.createdAt, m.createdAt)) {
        items.add(_SeparadorDia(texto: diaConversacion(m.createdAt, ahora)));
      }
    }
    return GestureDetector(
      onTap: () => _foco.unfocus(),
      child: ListView(
        reverse: true,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        children: items,
      ),
    );
  }

  static bool _mismoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Widget _buildEntrada() {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, -2)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            IconButton(
              onPressed: _enviando ? null : _enviarFoto,
              tooltip: 'Enviar foto',
              icon: const Icon(Icons.add_photo_alternate_outlined, color: AppColors.verde, size: 26),
            ),
            if (widget.soyTaller)
              IconButton(
                onPressed: _enviando ? null : _pedirMedidas,
                tooltip: 'Pedir medidas',
                icon: const Icon(Icons.straighten_rounded, color: AppColors.verde, size: 26),
              ),
            Expanded(
              child: TextField(
                controller: _mensajeController,
                focusNode: _foco,
                textCapitalization: TextCapitalization.sentences,
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _enviarTexto(),
                decoration: InputDecoration(
                  hintText: 'Escribe un mensaje…',
                  hintStyle: const TextStyle(color: AppColors.textoGris),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  filled: true,
                  fillColor: AppColors.mutedBg,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide(color: AppColors.verde.withValues(alpha: 0.5)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: _hayTexto ? AppColors.verde : AppColors.verde.withValues(alpha: 0.35),
                shape: BoxShape.circle,
              ),
              child: IconButton(
                onPressed: _enviando || !_hayTexto ? null : _enviarTexto,
                tooltip: 'Enviar',
                icon: _enviando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded, color: Colors.white, size: 21),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SeparadorDia extends StatelessWidget {
  final String texto;
  const _SeparadorDia({required this.texto});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.verde.withValues(alpha: 0.15)),
        ),
        child: Text(
          texto,
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.verde),
        ),
      ),
    );
  }
}

class _Burbuja extends StatelessWidget {
  final Mensaje mensaje;
  final bool esMio;

  /// La última burbuja de un grupo lleva la "colita" hacia su lado.
  final bool conCola;
  final VoidCallback? onVerFoto;

  /// Solo para el cliente, en los mensajes que piden medidas.
  final VoidCallback? onMedir;

  const _Burbuja({
    required this.mensaje,
    required this.esMio,
    required this.conCola,
    this.onVerFoto,
    this.onMedir,
  });

  @override
  Widget build(BuildContext context) {
    const r = Radius.circular(18);
    const pico = Radius.circular(4);
    final texto = mensaje.texto;
    final colorTexto = esMio ? Colors.white : AppColors.textoOscuro;
    final colorHora = esMio ? Colors.white70 : AppColors.textoGris;

    return Padding(
      padding: EdgeInsets.only(bottom: conCola ? 10 : 3),
      child: Row(
        mainAxisAlignment: esMio ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: math.min(MediaQuery.of(context).size.width * 0.78, 420)),
            child: Container(
              padding: mensaje.imagenUrl != null
                  ? const EdgeInsets.all(4)
                  : const EdgeInsets.fromLTRB(14, 9, 12, 7),
              decoration: BoxDecoration(
                color: esMio ? AppColors.verde : Colors.white,
                gradient: esMio
                    ? const LinearGradient(
                        colors: [AppColors.primaryGreen, AppColors.accentGreen],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                border: esMio ? null : Border.all(color: AppColors.verde.withValues(alpha: 0.12)),
                borderRadius: BorderRadius.only(
                  topLeft: r,
                  topRight: r,
                  bottomLeft: !esMio && conCola ? pico : r,
                  bottomRight: esMio && conCola ? pico : r,
                ),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4, offset: const Offset(0, 2)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (mensaje.imagenUrl != null)
                    GestureDetector(
                      onTap: onVerFoto,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.network(
                          mensaje.imagenUrl!,
                          width: 240,
                          fit: BoxFit.cover,
                          loadingBuilder: (context, child, progreso) => progreso == null
                              ? child
                              : const SizedBox(
                                  width: 240,
                                  height: 180,
                                  child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                                ),
                          errorBuilder: (_, _, _) => Container(
                            width: 240,
                            height: 120,
                            color: AppColors.mutedBg,
                            child: const Icon(Icons.broken_image_outlined, color: AppColors.textoGris),
                          ),
                        ),
                      ),
                    ),
                  if (texto.isNotEmpty)
                    Padding(
                      padding: mensaje.imagenUrl != null
                          ? const EdgeInsets.fromLTRB(8, 8, 8, 0)
                          : EdgeInsets.zero,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        widthFactor: 1,
                        child: Text(texto, style: TextStyle(color: colorTexto, fontSize: 15, height: 1.35)),
                      ),
                    ),
                  if (onMedir != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: FilledButton.icon(
                        onPressed: onMedir,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.verde,
                          visualDensity: VisualDensity.compact,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.straighten_rounded, size: 18),
                        label: const Text('Medirme ahora'),
                      ),
                    ),
                  Padding(
                    padding: mensaje.imagenUrl != null
                        ? const EdgeInsets.fromLTRB(0, 4, 8, 4)
                        : const EdgeInsets.only(top: 3),
                    child: Text(hora12(mensaje.createdAt), style: TextStyle(color: colorHora, fontSize: 10.5)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Fondo con íconos de sastrería tenues, al estilo de WhatsApp.
class _MarcaDeAgua extends CustomPainter {
  const _MarcaDeAgua();

  static const _iconos = [
    Icons.content_cut,
    Icons.straighten,
    Icons.checkroom,
    Icons.dry_cleaning,
    Icons.iron_outlined,
    Icons.style_outlined,
    Icons.design_services_outlined,
    Icons.local_laundry_service_outlined,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    const paso = 74.0;
    var fila = 0;
    for (var y = 18.0; y < size.height + paso; y += paso, fila++) {
      final desplazamiento = fila.isOdd ? paso / 2 : 0.0;
      var columna = 0;
      for (var x = 14.0 + desplazamiento; x < size.width + paso; x += paso, columna++) {
        final icono = _iconos[(fila * 3 + columna) % _iconos.length];
        final pintor = TextPainter(
          text: TextSpan(
            text: String.fromCharCode(icono.codePoint),
            style: TextStyle(
              fontFamily: icono.fontFamily,
              package: icono.fontPackage,
              fontSize: 24,
              color: AppColors.verde.withValues(alpha: 0.07),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate((columna + fila).isEven ? -0.35 : 0.3);
        pintor.paint(canvas, Offset(-pintor.width / 2, -pintor.height / 2));
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MarcaDeAgua oldDelegate) => false;
}

/// El taller elige qué medidas pedirle al cliente.
class _HojaPedirMedidas extends StatefulWidget {
  const _HojaPedirMedidas();

  @override
  State<_HojaPedirMedidas> createState() => _HojaPedirMedidasState();
}

class _HojaPedirMedidasState extends State<_HojaPedirMedidas> {
  String _genero = MeasuresCatalog.dama;
  final Set<String> _elegidas = {};

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.92,
      builder: (context, scroll) => Column(
        children: [
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              children: [
                const Text(
                  'Pedir medidas',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textoOscuro),
                ),
                const SizedBox(height: 4),
                const Text(
                  'El cliente recibe un botón para tomárselas, a mano o con la cámara.',
                  style: TextStyle(color: AppColors.textoGris),
                ),
                const SizedBox(height: 14),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: MeasuresCatalog.dama, icon: Icon(Icons.woman), label: Text('Dama')),
                    ButtonSegment(value: MeasuresCatalog.caballero, icon: Icon(Icons.man), label: Text('Caballero')),
                  ],
                  selected: {_genero},
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: AppColors.verde,
                    selectedForegroundColor: Colors.white,
                  ),
                  onSelectionChanged: (s) => setState(() {
                    _genero = s.first;
                    _elegidas.clear();
                  }),
                ),
                for (final seccion in MeasuresCatalog.secciones(_genero)) ...[
                  const SizedBox(height: 14),
                  Text(
                    seccion.titulo,
                    style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.verde),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final m in seccion.medidas)
                        FilterChip(
                          label: Text(m.etiqueta),
                          selected: _elegidas.contains(m.clave),
                          selectedColor: AppColors.verdeSuave,
                          checkmarkColor: AppColors.verde,
                          onSelected: (v) => setState(() => v ? _elegidas.add(m.clave) : _elegidas.remove(m.clave)),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: FilledButton.icon(
                onPressed: _elegidas.isEmpty
                    ? null
                    : () => Navigator.pop(context, [
                          for (final m in MeasuresCatalog.campos(_genero))
                            if (_elegidas.contains(m.clave)) m.clave,
                        ]),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.verde,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.send_rounded),
                label: Text(
                  _elegidas.isEmpty
                      ? 'Elige las medidas'
                      : 'Pedir ${_elegidas.length} ${_elegidas.length == 1 ? 'medida' : 'medidas'}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
