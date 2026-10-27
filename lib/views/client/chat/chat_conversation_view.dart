import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/app_colors.dart';
import '../widgets/order_detail_sheet.dart';
import 'chat_store.dart';

/// Pantalla de conversación entre el cliente y un taller.
/// Permite enviar texto, fotos, fichas de medidas y agendar citas de prueba.
class ChatConversationView extends StatefulWidget {
  final String conversacionId;

  const ChatConversationView({super.key, required this.conversacionId});

  @override
  State<ChatConversationView> createState() => _ChatConversationViewState();
}

class _ChatConversationViewState extends State<ChatConversationView> {
  final ChatStore _store = ChatStore.instance;
  final TextEditingController _textoController = TextEditingController();
  final FocusNode _focus = FocusNode();
  final ImagePicker _picker = ImagePicker();
  bool _hayTexto = false;

  late final Conversacion _c = _store.porId(widget.conversacionId);

  static const Map<String, String> _etiquetasMedidas = {
    'pecho': 'Pecho',
    'cintura': 'Cintura',
    'cadera': 'Cadera',
    'largo_manga': 'Manga',
    'hombros': 'Hombros',
  };

  @override
  void initState() {
    super.initState();
    _store.addListener(_marcarLeidos);
    WidgetsBinding.instance.addPostFrameCallback((_) => _marcarLeidos());
    _textoController.addListener(() {
      final hay = _textoController.text.trim().isNotEmpty;
      if (hay != _hayTexto) setState(() => _hayTexto = hay);
    });
  }

  @override
  void dispose() {
    _store.removeListener(_marcarLeidos);
    _textoController.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Mientras la conversación está abierta, los mensajes entrantes quedan leídos
  void _marcarLeidos() {
    if (_c.noLeidos > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _store.marcarLeida(_c);
      });
    }
  }

  // ==========================================
  // ENVÍO DE MENSAJES
  // ==========================================

  void _enviarTexto([String? texto]) {
    final contenido = (texto ?? _textoController.text).trim();
    if (contenido.isEmpty) return;
    _store.enviar(
      _c,
      ChatMessage(deMi: true, fecha: DateTime.now(), texto: contenido),
    );
    if (texto == null) _textoController.clear();
  }

  Future<void> _enviarFoto(ImageSource origen) async {
    try {
      final XFile? foto = await _picker.pickImage(
        source: origen,
        maxWidth: 1280,
        imageQuality: 75,
      );
      if (foto == null) return;
      final bytes = await foto.readAsBytes();
      final pie = _textoController.text.trim();
      _store.enviar(
        _c,
        ChatMessage(
          deMi: true,
          fecha: DateTime.now(),
          tipo: TipoMensaje.imagen,
          imagen: bytes,
          texto: pie,
        ),
      );
      _textoController.clear();
    } catch (e) {
      debugPrint('Error al seleccionar foto: $e');
      _aviso(
        'No se pudo abrir la ${origen == ImageSource.camera ? 'cámara' : 'galería'}.',
      );
    }
  }

  void _aviso(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(texto), duration: const Duration(seconds: 2)),
    );
  }

  /// Consulta las fichas de `medidas_clientes` del cliente para compartir una
  Future<void> _compartirMedidas() async {
    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser;

    final fichasFuture = user == null
        ? Future.value(<Map<String, dynamic>>[])
        : supabase
              .from('medidas_clientes')
              .select('id, datos_medidas, created_at')
              .eq('cliente_id', user.id)
              .order('created_at', ascending: false)
              .then((res) => List<Map<String, dynamic>>.from(res as List));

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetContext).size.height * 0.7,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: fichasFuture,
                builder: (context, snap) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SheetHandle(),
                      _tituloSheet(
                        'Compartir medidas',
                        'Elige la ficha que quieres enviar al taller.',
                      ),
                      const SizedBox(height: 14),
                      if (snap.connectionState != ConnectionState.done)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: AppColors.primaryGreen,
                            ),
                          ),
                        )
                      else if (snap.hasError || (snap.data ?? []).isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.bgColor,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            snap.hasError
                                ? 'No pudimos cargar tus medidas. Revisa tu conexión e inténtalo de nuevo.'
                                : 'Aún no tienes fichas de medidas. Regístralas en Perfil › Mis medidas.',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textGrey,
                              height: 1.4,
                            ),
                          ),
                        )
                      else
                        Flexible(
                          child: ListView(
                            shrinkWrap: true,
                            children: snap.data!.map((ficha) {
                              final raw = ficha['datos_medidas'];
                              final datos = raw is Map
                                  ? Map<String, dynamic>.from(raw)
                                  : <String, dynamic>{};
                              final nombre =
                                  (datos['nombre_ficha'] ??
                                          datos['nombre'] ??
                                          'Ficha de medidas')
                                      .toString();
                              final valores = <String, String>{
                                for (final e in _etiquetasMedidas.entries)
                                  if (datos[e.key] != null &&
                                      datos[e.key].toString().isNotEmpty)
                                    e.value: '${datos[e.key]} cm',
                              };
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Material(
                                  color: AppColors.bgColor,
                                  borderRadius: BorderRadius.circular(14),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () {
                                      Navigator.pop(sheetContext);
                                      _store.enviar(
                                        _c,
                                        ChatMessage(
                                          deMi: true,
                                          fecha: DateTime.now(),
                                          tipo: TipoMensaje.medidas,
                                          medidasNombre: nombre,
                                          medidas: valores,
                                        ),
                                      );
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.straighten,
                                            color: AppColors.primaryGreen,
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  nombre,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    color: AppColors.textDark,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  valores.isEmpty
                                                      ? 'Sin medidas registradas'
                                                      : valores.entries
                                                            .map(
                                                              (e) =>
                                                                  '${e.key} ${e.value}',
                                                            )
                                                            .join(' · '),
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppColors.textGrey,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const Icon(
                                            Icons.send_rounded,
                                            size: 18,
                                            color: AppColors.primaryGreen,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  /// Selector propio de día y hora para proponer una cita de prueba
  Future<void> _agendarCita() async {
    final hoy = DateTime.now();
    final dias = List.generate(
      10,
      (i) => DateTime(hoy.year, hoy.month, hoy.day + i + 1),
    ).where((d) => d.weekday != DateTime.sunday).take(7).toList();
    const horas = [9, 10, 11, 14, 15, 16, 17];
    DateTime diaSel = dias.first;
    int? horaSel;

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheet) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SheetHandle(),
                    _tituloSheet(
                      'Agendar prueba',
                      'Propón un día y una hora para ir al taller.',
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 68,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: dias.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, i) {
                          final d = dias[i];
                          final activo = ChatFormat.mismoDia(d, diaSel);
                          final partes = ChatFormat.fechaCorta(d).split(' ');
                          return GestureDetector(
                            onTap: () => setSheet(() => diaSel = d),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              width: 56,
                              decoration: BoxDecoration(
                                color: activo
                                    ? AppColors.primaryGreen
                                    : AppColors.bgColor,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: activo
                                      ? AppColors.primaryGreen
                                      : AppColors.borderColor,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    partes[0],
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: activo
                                          ? Colors.white70
                                          : AppColors.textGrey,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    partes[1],
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: activo
                                          ? Colors.white
                                          : AppColors.textDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: horas.map((h) {
                        final activo = h == horaSel;
                        return ChoiceChip(
                          label: Text('${h.toString().padLeft(2, '0')}:00'),
                          selected: activo,
                          onSelected: (_) => setSheet(() => horaSel = h),
                          showCheckmark: false,
                          selectedColor: AppColors.primaryGreen,
                          backgroundColor: AppColors.bgColor,
                          side: BorderSide(
                            color: activo
                                ? AppColors.primaryGreen
                                : AppColors.borderColor,
                          ),
                          labelStyle: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: activo ? Colors.white : AppColors.textDark,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: horaSel == null
                            ? null
                            : () {
                                Navigator.pop(sheetContext);
                                final cita = DateTime(
                                  diaSel.year,
                                  diaSel.month,
                                  diaSel.day,
                                  horaSel!,
                                );
                                _store.enviar(
                                  _c,
                                  ChatMessage(
                                    deMi: true,
                                    fecha: DateTime.now(),
                                    tipo: TipoMensaje.cita,
                                    cita: cita,
                                  ),
                                );
                              },
                        icon: const Icon(Icons.event_available, size: 18),
                        label: const Text('Enviar propuesta'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryGreen,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _mostrarAdjuntos() {
    _focus.unfocus();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        Widget accion(
          IconData icono,
          String texto,
          Color color,
          VoidCallback onTap,
        ) {
          return InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              Navigator.pop(sheetContext);
              onTap();
            },
            child: SizedBox(
              width: 76,
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(icono, color: color, size: 26),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    texto,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textDark,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SheetHandle(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    accion(
                      Icons.photo_library_outlined,
                      'Galería',
                      AppColors.accentGreen,
                      () => _enviarFoto(ImageSource.gallery),
                    ),
                    accion(
                      Icons.photo_camera_outlined,
                      'Cámara',
                      AppColors.primaryGreen,
                      () => _enviarFoto(ImageSource.camera),
                    ),
                    accion(
                      Icons.straighten,
                      'Mis\nmedidas',
                      AppColors.goldDark,
                      _compartirMedidas,
                    ),
                    accion(
                      Icons.event_outlined,
                      'Agendar\nprueba',
                      const Color(0xFF1E40AF),
                      _agendarCita,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _tituloSheet(String titulo, String subtitulo) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: const TextStyle(
            fontFamily: 'Georgia',
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitulo,
          style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey),
        ),
      ],
    );
  }

  // ==========================================
  // BUILD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: AppColors.bgColor,
          appBar: _buildAppBar(),
          body: Column(
            children: [
              if (_c.pedido != null) _buildBannerPedido(_c.pedido!),
              Expanded(child: _buildMensajes()),
              if (!_hayTexto) _buildRespuestasRapidas(),
              _buildEntrada(),
            ],
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final subtitulo = _c.escribiendo
        ? 'Escribiendo…'
        : _c.enLinea
        ? 'En línea'
        : _c.especialidad;

    return AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleSpacing: 0,
      iconTheme: const IconThemeData(color: AppColors.textDark),
      shape: const Border(bottom: BorderSide(color: AppColors.borderColor)),
      title: Row(
        children: [
          TallerAvatar(nombre: _c.taller, size: 40, enLinea: _c.enLinea),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _c.taller,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                Text(
                  subtitulo,
                  style: TextStyle(
                    fontSize: 12,
                    fontStyle: _c.escribiendo
                        ? FontStyle.italic
                        : FontStyle.normal,
                    color: _c.escribiendo || _c.enLinea
                        ? AppColors.accentGreen
                        : AppColors.textGrey,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, color: AppColors.textDark),
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          onSelected: (v) {
            if (v == 'fijar') _store.alternarFijada(_c);
            if (v == 'pedido') showOrderDetailSheet(context, _c.pedido!);
            if (v == 'medidas') _compartirMedidas();
            if (v == 'cita') _agendarCita();
          },
          itemBuilder: (_) => [
            if (_c.pedido != null)
              const PopupMenuItem(value: 'pedido', child: Text('Ver pedido')),
            const PopupMenuItem(value: 'cita', child: Text('Agendar prueba')),
            const PopupMenuItem(
              value: 'medidas',
              child: Text('Compartir medidas'),
            ),
            PopupMenuItem(
              value: 'fijar',
              child: Text(_c.fijada ? 'Desfijar chat' : 'Fijar chat'),
            ),
          ],
        ),
      ],
    );
  }

  /// Pedido vinculado a la conversación, siempre visible arriba
  Widget _buildBannerPedido(Map<String, dynamic> pedido) {
    final estado = pedido['estado'] as String;
    final fecha = pedido['fechaEntrega'] as DateTime;

    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: () => showOrderDetailSheet(context, pedido),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.borderColor)),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.estadoFondo(estado),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  pedido['icono'] as IconData,
                  color: AppColors.estado(estado),
                  size: 20,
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
                            pedido['prenda'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textDark,
                            ),
                          ),
                        ),
                        Text(
                          OrderUtils.textoDias(fecha),
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textGrey,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: LinearProgressIndicator(
                              value: OrderUtils.progreso(estado),
                              minHeight: 4,
                              backgroundColor: AppColors.mutedBg,
                              valueColor: AlwaysStoppedAnimation(
                                AppColors.estado(estado),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          estado,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppColors.estado(estado),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right,
                color: AppColors.textGrey,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // LISTA DE MENSAJES
  // ==========================================

  Widget _buildMensajes() {
    final mensajes = _c.mensajes;
    // Elementos en orden inverso (el más reciente abajo) con separadores de día
    final items = <Widget>[];
    if (_c.escribiendo) items.add(const _IndicadorEscribiendo());
    for (var i = mensajes.length - 1; i >= 0; i--) {
      final m = mensajes[i];
      final siguiente = i + 1 < mensajes.length ? mensajes[i + 1] : null;
      final anterior = i > 0 ? mensajes[i - 1] : null;
      final agrupado =
          siguiente != null &&
          siguiente.deMi == m.deMi &&
          ChatFormat.mismoDia(siguiente.fecha, m.fecha);
      items.add(_buildBurbuja(m, ultimoDelGrupo: !agrupado));
      if (anterior == null || !ChatFormat.mismoDia(anterior.fecha, m.fecha)) {
        items.add(_separadorDia(m.fecha));
      }
    }

    return GestureDetector(
      onTap: () => _focus.unfocus(),
      child: ListView(
        reverse: true,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        children: items,
      ),
    );
  }

  Widget _separadorDia(DateTime fecha) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.mutedBg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          ChatFormat.separador(fecha),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.textGrey,
          ),
        ),
      ),
    );
  }

  Widget _buildBurbuja(ChatMessage m, {required bool ultimoDelGrupo}) {
    final esMio = m.deMi;
    final fondo = esMio ? AppColors.primaryGreen : Colors.white;
    final colorTexto = esMio ? Colors.white : AppColors.textDark;
    final colorMeta = esMio ? Colors.white70 : AppColors.textGrey;
    const r = Radius.circular(18);
    const rPico = Radius.circular(4);

    final contenido = switch (m.tipo) {
      TipoMensaje.imagen => _contenidoImagen(m, colorTexto),
      TipoMensaje.medidas => _contenidoMedidas(m, esMio),
      TipoMensaje.cita => _contenidoCita(m, esMio),
      TipoMensaje.propuestaCita => _contenidoPropuesta(m),
      TipoMensaje.texto => Text(
        m.texto,
        style: TextStyle(fontSize: 14.5, height: 1.35, color: colorTexto),
      ),
    };

    final meta = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          ChatFormat.hora(m.fecha),
          style: TextStyle(fontSize: 10.5, color: colorMeta),
        ),
        if (esMio) ...[
          const SizedBox(width: 3),
          Icon(
            m.leido ? Icons.done_all : Icons.done,
            size: 14,
            color: m.leido ? AppColors.gold : colorMeta,
          ),
        ],
      ],
    );

    return Padding(
      padding: EdgeInsets.only(bottom: ultimoDelGrupo ? 10 : 3),
      child: Row(
        mainAxisAlignment: esMio
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.78,
            ),
            child: GestureDetector(
              onLongPress: m.texto.isEmpty
                  ? null
                  : () {
                      Clipboard.setData(ClipboardData(text: m.texto));
                      _aviso('Mensaje copiado');
                    },
              child: Container(
                padding: m.tipo == TipoMensaje.imagen
                    ? const EdgeInsets.all(4)
                    : const EdgeInsets.fromLTRB(12, 9, 12, 7),
                decoration: BoxDecoration(
                  color: fondo,
                  border: esMio
                      ? null
                      : Border.all(color: AppColors.borderColor),
                  borderRadius: BorderRadius.only(
                    topLeft: r,
                    topRight: r,
                    bottomLeft: !esMio && ultimoDelGrupo ? rPico : r,
                    bottomRight: esMio && ultimoDelGrupo ? rPico : r,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    contenido,
                    const SizedBox(height: 4),
                    Padding(
                      padding: m.tipo == TipoMensaje.imagen
                          ? const EdgeInsets.fromLTRB(0, 0, 8, 4)
                          : EdgeInsets.zero,
                      child: meta,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _contenidoImagen(ChatMessage m, Color colorTexto) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: () => _verImagen(m),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.memory(m.imagen!, width: 230, fit: BoxFit.cover),
          ),
        ),
        if (m.texto.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: Text(
              m.texto,
              style: TextStyle(fontSize: 14.5, color: colorTexto),
            ),
          ),
      ],
    );
  }

  void _verImagen(ChatMessage m) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogContext) => GestureDetector(
        onTap: () => Navigator.pop(dialogContext),
        child: InteractiveViewer(child: Center(child: Image.memory(m.imagen!))),
      ),
    );
  }

  /// Encabezado común de las tarjetas especiales (medidas, cita)
  Widget _encabezadoTarjeta(IconData icono, String titulo, bool esMio) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: esMio
                ? Colors.white.withValues(alpha: 0.15)
                : AppColors.lightGreen,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icono,
            size: 16,
            color: esMio ? AppColors.gold : AppColors.primaryGreen,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            titulo,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: esMio ? Colors.white : AppColors.textDark,
            ),
          ),
        ),
      ],
    );
  }

  Widget _contenidoMedidas(ChatMessage m, bool esMio) {
    final valores = m.medidas ?? {};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _encabezadoTarjeta(
          Icons.straighten,
          m.medidasNombre ?? 'Medidas',
          esMio,
        ),
        const SizedBox(height: 10),
        if (valores.isEmpty)
          Text(
            'Ficha sin medidas registradas',
            style: TextStyle(
              fontSize: 12.5,
              color: esMio ? Colors.white70 : AppColors.textGrey,
            ),
          )
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: valores.entries.map((e) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: esMio
                      ? Colors.white.withValues(alpha: 0.12)
                      : AppColors.bgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${e.key} ',
                        style: TextStyle(
                          color: esMio ? Colors.white70 : AppColors.textGrey,
                        ),
                      ),
                      TextSpan(
                        text: e.value,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: esMio ? Colors.white : AppColors.textDark,
                        ),
                      ),
                    ],
                  ),
                  style: const TextStyle(fontSize: 12),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  Widget _contenidoCita(ChatMessage m, bool esMio) {
    final cita = m.cita!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _encabezadoTarjeta(Icons.event_available, 'Cita de prueba', esMio),
        const SizedBox(height: 10),
        Text(
          '${ChatFormat.fechaCorta(cita)} · ${ChatFormat.hora(cita)}',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: esMio ? Colors.white : AppColors.textDark,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          _c.taller,
          style: TextStyle(
            fontSize: 12,
            color: esMio ? Colors.white70 : AppColors.textGrey,
          ),
        ),
      ],
    );
  }

  /// Propuesta de horarios del taller: el cliente confirma con un toque
  Widget _contenidoPropuesta(ChatMessage m) {
    final elegida = m.opcionElegida;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _encabezadoTarjeta(Icons.event_outlined, m.texto, false),
        const SizedBox(height: 4),
        Text(
          elegida == null
              ? 'Toca un horario para confirmarlo'
              : 'Horario confirmado',
          style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
        ),
        const SizedBox(height: 10),
        ...m.opciones!.map((op) {
          final esElegida = elegida != null && op == elegida;
          final deshabilitada = elegida != null && !esElegida;
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: SizedBox(
              width: 220,
              child: OutlinedButton(
                onPressed: elegida != null
                    ? null
                    : () => _store.elegirHorario(_c, m, op),
                style: OutlinedButton.styleFrom(
                  backgroundColor: esElegida
                      ? AppColors.primaryGreen
                      : Colors.white,
                  foregroundColor: AppColors.primaryGreen,
                  disabledForegroundColor: esElegida
                      ? Colors.white
                      : AppColors.textGrey,
                  side: BorderSide(
                    color: esElegida
                        ? AppColors.primaryGreen
                        : deshabilitada
                        ? AppColors.borderColor
                        : AppColors.primaryGreen.withValues(alpha: 0.4),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      esElegida ? Icons.check_circle : Icons.schedule,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${ChatFormat.fechaCorta(op)} · ${ChatFormat.hora(op)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  // ==========================================
  // RESPUESTAS RÁPIDAS Y CAJA DE TEXTO
  // ==========================================

  Widget _buildRespuestasRapidas() {
    final sugerencias = <String>[
      if (_c.pedido != null) '¿Cómo va mi pedido?',
      if (_c.pedido != null) '¿Cuándo puedo recogerlo?',
      if (_c.pedido == null) '¿Cuánto cuesta un arreglo?',
      '¡Gracias! 🙌',
    ];

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
        itemCount: sugerencias.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          return ActionChip(
            label: Text(sugerencias[i]),
            onPressed: () => _enviarTexto(sugerencias[i]),
            backgroundColor: Colors.white,
            side: const BorderSide(color: AppColors.borderColor),
            shape: const StadiumBorder(),
            labelStyle: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryGreen,
            ),
            visualDensity: VisualDensity.compact,
          );
        },
      ),
    );
  }

  Widget _buildEntrada() {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.borderColor)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            IconButton(
              onPressed: _mostrarAdjuntos,
              tooltip: 'Adjuntar',
              icon: const Icon(
                Icons.add_circle_outline,
                color: AppColors.primaryGreen,
                size: 28,
              ),
            ),
            Expanded(
              child: TextField(
                controller: _textoController,
                focusNode: _focus,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _enviarTexto(),
                decoration: InputDecoration(
                  hintText: 'Escribe un mensaje…',
                  hintStyle: const TextStyle(
                    color: AppColors.textGrey,
                    fontSize: 14.5,
                  ),
                  filled: true,
                  fillColor: AppColors.bgColor,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 11,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: const BorderSide(color: AppColors.borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: const BorderSide(color: AppColors.borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: const BorderSide(color: AppColors.primaryGreen),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              transitionBuilder: (child, anim) =>
                  ScaleTransition(scale: anim, child: child),
              child: _hayTexto
                  ? IconButton.filled(
                      key: const ValueKey('enviar'),
                      onPressed: _enviarTexto,
                      tooltip: 'Enviar',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.primaryGreen,
                      ),
                      icon: const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    )
                  : IconButton(
                      key: const ValueKey('camara'),
                      onPressed: () => _enviarFoto(ImageSource.camera),
                      tooltip: 'Tomar foto',
                      icon: const Icon(
                        Icons.photo_camera_outlined,
                        color: AppColors.textGrey,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Burbuja animada de "escribiendo…" del taller
class _IndicadorEscribiendo extends StatefulWidget {
  const _IndicadorEscribiendo();

  @override
  State<_IndicadorEscribiendo> createState() => _IndicadorEscribiendoState();
}

class _IndicadorEscribiendoState extends State<_IndicadorEscribiendo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.borderColor),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomRight: Radius.circular(18),
            bottomLeft: Radius.circular(4),
          ),
        ),
        child: AnimatedBuilder(
          animation: _anim,
          builder: (context, _) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(3, (i) {
                final t = ((_anim.value - i * 0.2) % 1.0);
                final opacidad = t < 0.5
                    ? 0.3 + t * 1.4
                    : 1.0 - (t - 0.5) * 1.4;
                return Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: AppColors.textGrey.withValues(
                      alpha: opacidad.clamp(0.25, 1.0),
                    ),
                    shape: BoxShape.circle,
                  ),
                );
              }),
            );
          },
        ),
      ),
    );
  }
}
