import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../controllers/pedido_detalle_controller.dart';
import '../../controllers/tailor_clientes_controller.dart';
import '../../controllers/tailor_home_controller.dart';
import '../../core/app_colors.dart';
import '../../core/app_error.dart';
import '../../core/formatos.dart';
import '../../models/pedido.dart';
import '../../models/usuario.dart';
import '../../services/pedido_service.dart';
import '../../shared/widgets/estado_pedido_chip.dart';
import 'clients/cliente_form_sheet.dart';
import 'orders/editar_pedido_sheet.dart';
import 'orders/nuevo_pedido_sheet.dart';
import 'orders/pedido_detalle_view.dart';

/// Pantalla de Inicio del sastre: bienvenida, resumen del día, solicitudes
/// por cotizar, entregas de la semana, mensajes y accesos rápidos.
/// Se actualiza sola cuando cambian los pedidos o los mensajes del taller.
class TailorHomeView extends StatefulWidget {
  final String tallerId;
  final AppRole rol;
  final VoidCallback onVerPedidos;
  final VoidCallback onVerClientes;
  final VoidCallback? onVerChat;
  final VoidCallback? onVerPerfil;

  /// Cambia cada vez que el usuario vuelve a esta pestaña, para recargar.
  final int recarga;

  /// Solo para pruebas y vistas previas; normalmente se crea uno propio.
  final TailorHomeController? controller;

  const TailorHomeView({
    super.key,
    required this.tallerId,
    required this.onVerPedidos,
    required this.onVerClientes,
    this.rol = AppRole.tailor,
    this.onVerChat,
    this.onVerPerfil,
    this.recarga = 0,
    this.controller,
  });

  @override
  State<TailorHomeView> createState() => _TailorHomeViewState();
}

class _TailorHomeViewState extends State<TailorHomeView> {
  late final TailorHomeController _controller;
  late DateTime _diaSeleccionado;

  RealtimeChannel? _canal;
  Timer? _recargaPendiente;
  int _mensajesSinLeer = 0;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ??
        TailorHomeController(tallerId: widget.tallerId);
    _diaSeleccionado = _controller.diasSemana.first;
    _controller.cargar();
    if (widget.controller == null) {
      _contarMensajes();
      _escucharCambios();
    }
  }

  @override
  void didUpdateWidget(TailorHomeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.recarga != oldWidget.recarga) _recargar(silencioso: true);
  }

  @override
  void dispose() {
    _recargaPendiente?.cancel();
    final canal = _canal;
    if (canal != null) Supabase.instance.client.removeChannel(canal);
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  // ==========================================
  // DATOS Y TIEMPO REAL
  // ==========================================

  Future<void> _recargar({bool silencioso = false}) async {
    await Future.wait([
      _controller.cargar(silencioso: silencioso),
      if (widget.controller == null) _contarMensajes(),
    ]);
  }

  /// Suma de mensajes de clientes sin leer en las conversaciones del taller
  Future<void> _contarMensajes() async {
    try {
      final filas = await Supabase.instance.client
          .from('conversaciones')
          .select('no_leidos_taller')
          .eq('taller_id', widget.tallerId);
      final total = (filas as List).fold<int>(
        0,
        (suma, f) => suma + ((f['no_leidos_taller'] as int?) ?? 0),
      );
      if (mounted) setState(() => _mensajesSinLeer = total);
    } catch (e) {
      debugPrint('No se pudieron contar los mensajes: $e');
    }
  }

  /// Recarga sin parpadeo cuando cambian pedidos o mensajes del taller
  void _escucharCambios() {
    void programar() {
      _recargaPendiente?.cancel();
      _recargaPendiente = Timer(
        const Duration(milliseconds: 400),
        () => _recargar(silencioso: true),
      );
    }

    final filtro = PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: 'taller_id',
      value: widget.tallerId,
    );
    _canal = Supabase.instance.client
        .channel('inicio-taller-${widget.tallerId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'pedidos',
          filter: filtro,
          callback: (_) => programar(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'conversaciones',
          filter: filtro,
          callback: (_) => programar(),
        )
        .subscribe();
  }

  // ==========================================
  // ACCIONES
  // ==========================================

  Future<void> _nuevoPedido() async {
    final creado = await mostrarNuevoPedido(context, widget.tallerId);
    if (creado != null) _recargar(silencioso: true);
  }

  Future<void> _nuevoCliente() async {
    final clientes = TailorClientesController(
      tallerId: widget.tallerId,
      rol: widget.rol,
    );
    final creado = await mostrarClienteForm(context, clientes);
    clientes.dispose();
    if (creado != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Cliente ${creado.nombreCompleto} registrado')),
      );
    }
  }

  Future<void> _abrirPedido(Pedido pedido) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PedidoDetalleView(pedido: pedido, rol: widget.rol),
      ),
    );
    _recargar(silencioso: true);
  }

  bool _procesandoSolicitud = false;

  /// Aceptar: se abre el formulario del pedido para ponerle precio, fecha
  /// y notas. Al guardarlo deja de ser una solicitud por cotizar.
  Future<void> _aceptarSolicitud(Pedido pedido) async {
    final detalle = PedidoDetalleController(pedido: pedido, rol: widget.rol);
    final guardado = await mostrarEditarPedido(context, detalle);
    detalle.dispose();
    if (guardado != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Solicitud de ${pedido.clienteNombre ?? 'el cliente'} aceptada'),
        backgroundColor: AppColors.primaryGreen,
      ),
    );
    _recargar(silencioso: true);
  }

  /// Rechazar: se avisa al cliente por el chat y la solicitud se borra.
  Future<void> _rechazarSolicitud(Pedido pedido) async {
    final nombre = pedido.clienteNombre ?? 'el cliente';
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rechazar solicitud'),
        content: Text(
          'Le enviaremos un mensaje a $nombre avisando que no aceptaste su '
          'solicitud, y la solicitud se eliminará.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Rechazar'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;

    setState(() => _procesandoSolicitud = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await PedidoService().rechazarSolicitud(pedido.id);
      messenger.showSnackBar(
        SnackBar(
          content: Text('Solicitud rechazada. Le avisamos a $nombre.'),
          backgroundColor: AppColors.primaryGreen,
        ),
      );
      await _recargar(silencioso: true);
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(mensajeDeError(e)), backgroundColor: AppColors.danger),
      );
    } finally {
      if (mounted) setState(() => _procesandoSolicitud = false);
    }
  }

  // ==========================================
  // BUILD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgColor,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            if (_controller.cargando && _controller.taller == null) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primaryGreen),
              );
            }
            if (_controller.errorCarga != null && _controller.taller == null) {
              return _buildError();
            }
            return RefreshIndicator(
              color: AppColors.primaryGreen,
              onRefresh: () => _recargar(silencioso: true),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                children: [
                  _buildEncabezado(),
                  const SizedBox(height: 20),
                  _buildTuDia(),
                  const SizedBox(height: 26),
                  _buildSolicitudes(),
                  _buildSemana(),
                  const SizedBox(height: 26),
                  _buildMensajes(),
                  const SizedBox(height: 26),
                  _tituloSeccion('Accesos rápidos'),
                  const SizedBox(height: 12),
                  _buildAccesos(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // ==========================================
  // 1. ENCABEZADO
  // ==========================================
  Widget _buildEncabezado() {
    final taller = _controller.taller;
    final nombre = _controller.nombreUsuario;
    final hoy = _controller.ahora;
    final iniciales = _iniciales(taller?.name ?? 'Taller');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.gold, width: 2),
                gradient: const LinearGradient(
                  colors: [AppColors.primaryGreen, AppColors.accentGreen],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: ClipOval(
                child: taller?.bannerUrl != null
                    ? Image.network(
                        taller!.bannerUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _textoIniciales(iniciales),
                      )
                    : _textoIniciales(iniciales),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nombre == null ? saludo(hoy) : '${saludo(hoy)}, $nombre',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Georgia',
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${taller?.name ?? 'Tu taller'} · ${fechaLarga(hoy)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textGrey,
                    ),
                  ),
                ],
              ),
            ),
            _botonCircular(
              icono: Icons.chat_bubble_outline,
              insignia: _mensajesSinLeer,
              onTap: widget.onVerChat,
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              const Icon(Icons.auto_awesome, size: 18, color: AppColors.goldDark),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _resumenDelDia(),
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: AppColors.textDark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _resumenDelDia() {
    final hoy = _controller.entregasHoy;
    final solicitudes = _controller.porCotizar.length;
    final atrasados = _controller.atrasados;
    final partes = <String>[
      if (hoy > 0) '$hoy ${hoy == 1 ? 'entrega' : 'entregas'} hoy',
      if (solicitudes > 0)
        '$solicitudes ${solicitudes == 1 ? 'solicitud nueva' : 'solicitudes nuevas'}',
      if (atrasados > 0)
        '$atrasados ${atrasados == 1 ? 'pedido atrasado' : 'pedidos atrasados'}',
    ];
    if (partes.isEmpty) return 'Todo al día. ¡Buen trabajo! No hay pendientes urgentes hoy.';
    final texto = partes.length == 1
        ? partes.first
        : '${partes.sublist(0, partes.length - 1).join(', ')} y ${partes.last}';
    return 'Hoy tienes $texto.';
  }

  // ==========================================
  // 2. TU DÍA
  // ==========================================
  Widget _buildTuDia() {
    final atrasados = _controller.atrasados;
    final activos = _controller.pedidos.where((p) => p.activo).length;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryGreen, AppColors.accentGreen],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryGreen.withValues(alpha: 0.28),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -14,
            top: -14,
            child: Icon(
              Icons.content_cut,
              size: 96,
              color: Colors.white.withValues(alpha: 0.06),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'TU DÍA',
                      style: TextStyle(
                        color: AppColors.primaryGreen,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$activos ${activos == 1 ? 'pedido activo' : 'pedidos activos'}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              IntrinsicHeight(
                child: Row(
                  children: [
                    _metricaDia(
                      '${_controller.entregasHoy}',
                      'Entregas hoy',
                      Icons.today_outlined,
                    ),
                    _divisorDia(),
                    _metricaDia(
                      '$atrasados',
                      'Atrasados',
                      Icons.warning_amber_rounded,
                      alerta: atrasados > 0,
                    ),
                    _divisorDia(),
                    _metricaDia(
                      '${_controller.entregasSemana}',
                      'Esta semana',
                      Icons.date_range_outlined,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: widget.onVerPedidos,
                borderRadius: BorderRadius.circular(10),
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        'Ver todos los pedidos',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(width: 2),
                      Icon(Icons.chevron_right, color: Colors.white, size: 18),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metricaDia(String valor, String etiqueta, IconData icono, {bool alerta = false}) {
    return Expanded(
      child: InkWell(
        onTap: widget.onVerPedidos,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          children: [
            Icon(icono, size: 18, color: alerta ? const Color(0xFFFCA5A5) : AppColors.gold),
            const SizedBox(height: 6),
            Text(
              valor,
              style: TextStyle(
                fontFamily: 'Georgia',
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: alerta ? const Color(0xFFFCA5A5) : Colors.white,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              etiqueta,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11.5, color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }

  Widget _divisorDia() =>
      Container(width: 1, color: Colors.white.withValues(alpha: 0.15));

  // ==========================================
  // 3. SOLICITUDES POR COTIZAR
  // ==========================================
  Widget _buildSolicitudes() {
    final solicitudes = _controller.porCotizar;
    if (solicitudes.isEmpty) return const SizedBox.shrink();
    final visibles = solicitudes.take(3).toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _tituloSeccion(
            'Solicitudes por cotizar',
            contador: solicitudes.length,
            accion: solicitudes.length > visibles.length ? 'Ver todas' : null,
            onAccion: widget.onVerPedidos,
          ),
          const SizedBox(height: 4),
          const Text(
            'Acéptalas para ponerles precio y fecha, o recházalas y le avisamos al cliente.',
            style: TextStyle(fontSize: 12.5, color: AppColors.textGrey),
          ),
          const SizedBox(height: 12),
          ...visibles.map(_tarjetaSolicitud),
        ],
      ),
    );
  }

  Widget _tarjetaSolicitud(Pedido pedido) {
    final detalle = (pedido.observaciones ?? '').trim();
    final hace = _haceCuanto(pedido.createdAt);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _abrirPedido(pedido),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
            ),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _avatarCliente(pedido.clienteNombre ?? 'Cliente'),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  pedido.clienteNombre ?? 'Cliente',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textDark,
                                  ),
                                ),
                              ),
                              Text(
                                hace,
                                style: const TextStyle(fontSize: 11, color: AppColors.textGrey),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            detalle.isEmpty ? (pedido.prendaNombre ?? 'Pedido sin detalles') : detalle,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textGrey,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _procesandoSolicitud ? null : () => _rechazarSolicitud(pedido),
                        icon: const Icon(Icons.close_rounded, size: 18),
                        label: const Text('Rechazar', style: TextStyle(fontWeight: FontWeight.bold)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.danger,
                          side: BorderSide(color: AppColors.danger.withValues(alpha: 0.5)),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _procesandoSolicitud ? null : () => _aceptarSolicitud(pedido),
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text('Aceptar', style: TextStyle(fontWeight: FontWeight.bold)),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryGreen,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // 4. SEMANA DE ENTREGAS
  // ==========================================
  Widget _buildSemana() {
    final dias = _controller.diasSemana;
    if (!dias.any((d) => _mismoDia(d, _diaSeleccionado))) {
      _diaSeleccionado = dias.first;
    }
    final delDia = _controller.entregasDelDia(_diaSeleccionado);
    final sinFecha = _controller.activosSinFecha;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _tituloSeccion('Entregas de la semana'),
        const SizedBox(height: 12),
        SizedBox(
          height: 78,
          child: Row(
            children: dias.map((dia) {
              final cantidad = _controller.entregasDelDia(dia).length;
              final activo = _mismoDia(dia, _diaSeleccionado);
              final esHoy = _mismoDia(dia, dias.first);
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _diaSeleccionado = dia),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: activo ? AppColors.primaryGreen : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: activo ? AppColors.primaryGreen : AppColors.borderColor,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          esHoy ? 'Hoy' : _diaCorto(dia),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: activo ? Colors.white70 : AppColors.textGrey,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${dia.day}',
                          style: TextStyle(
                            fontFamily: 'Georgia',
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: activo ? Colors.white : AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        if (cantidad > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: activo ? AppColors.gold : AppColors.lightGreen,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$cantidad',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primaryGreen,
                              ),
                            ),
                          )
                        else
                          const SizedBox(height: 14),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        if (delDia.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderColor),
            ),
            child: Row(
              children: [
                const Icon(Icons.event_available_outlined, color: AppColors.accentGreen),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _mismoDia(_diaSeleccionado, dias.first)
                        ? 'No hay entregas para hoy.'
                        : 'No hay entregas el ${fechaCorta(_diaSeleccionado)}.',
                    style: const TextStyle(fontSize: 13, color: AppColors.textGrey),
                  ),
                ),
              ],
            ),
          )
        else
          ...delDia.map(_tarjetaEntrega),
        if (sinFecha > 0) ...[
          const SizedBox(height: 4),
          InkWell(
            onTap: widget.onVerPedidos,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 16, color: AppColors.warning),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '$sinFecha ${sinFecha == 1 ? 'pedido activo no tiene' : 'pedidos activos no tienen'} fecha de entrega',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.warning),
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: 18, color: AppColors.warning),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _tarjetaEntrega(Pedido pedido) {
    final color = colorEstado(pedido.estado);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _abrirPedido(pedido),
          child: Container(
            padding: const EdgeInsets.fromLTRB(0, 12, 12, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderColor),
            ),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 40,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pedido.clienteNombre ?? 'Cliente',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        pedido.prendaNombre ??
                            ((pedido.observaciones ?? '').trim().isEmpty
                                ? 'Pedido'
                                : pedido.observaciones!.trim()),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                EstadoPedidoChip(estado: pedido.estado),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // 5. MENSAJES
  // ==========================================
  Widget _buildMensajes() {
    final hay = _mensajesSinLeer > 0;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: widget.onVerChat,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: hay ? AppColors.infoLight : AppColors.lightGreen,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  hay ? Icons.mark_chat_unread_outlined : Icons.chat_bubble_outline,
                  color: hay ? AppColors.info : AppColors.primaryGreen,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hay
                          ? '$_mensajesSinLeer ${_mensajesSinLeer == 1 ? 'mensaje nuevo' : 'mensajes nuevos'}'
                          : 'Mensajes al día',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hay ? 'Tus clientes esperan respuesta' : 'No tienes mensajes sin leer',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textGrey),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // 6. ACCESOS RÁPIDOS
  // ==========================================
  Widget _buildAccesos() {
    final accesos = [
      (Icons.add_circle_outline, 'Nuevo\npedido', AppColors.primaryGreen, _nuevoPedido),
      (Icons.person_add_alt_1_outlined, 'Nuevo\ncliente', AppColors.accentGreen, _nuevoCliente),
      (Icons.receipt_long_outlined, 'Mis\npedidos', AppColors.info, widget.onVerPedidos),
      (Icons.checkroom_outlined, 'Mi\ncatálogo', AppColors.goldDark, widget.onVerPerfil),
    ];

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: accesos.map((a) {
        return InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: a.$4,
          child: SizedBox(
            width: 74,
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: a.$3.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(a.$1, color: a.$3, size: 26),
                ),
                const SizedBox(height: 8),
                Text(
                  a.$2,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11.5,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // ==========================================
  // AUXILIARES
  // ==========================================

  Widget _tituloSeccion(String titulo, {int? contador, String? accion, VoidCallback? onAccion}) {
    return Row(
      children: [
        Text(
          titulo,
          style: const TextStyle(
            fontFamily: 'Georgia',
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.textDark,
          ),
        ),
        if (contador != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.gold,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$contador',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryGreen,
              ),
            ),
          ),
        ],
        const Spacer(),
        if (accion != null)
          TextButton(
            onPressed: onAccion,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primaryGreen,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 32),
            ),
            child: Text(accion, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
      ],
    );
  }

  Widget _botonCircular({required IconData icono, int insignia = 0, VoidCallback? onTap}) {
    return Badge(
      isLabelVisible: insignia > 0,
      backgroundColor: AppColors.danger,
      label: Text(insignia > 99 ? '99+' : '$insignia'),
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(side: BorderSide(color: AppColors.borderColor)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Icon(icono, color: AppColors.textDark, size: 22),
          ),
        ),
      ),
    );
  }

  Widget _avatarCliente(String nombre) {
    return Container(
      width: 42,
      height: 42,
      decoration: const BoxDecoration(color: AppColors.cream, shape: BoxShape.circle),
      child: Center(
        child: Text(
          _iniciales(nombre),
          style: const TextStyle(
            fontFamily: 'Georgia',
            fontWeight: FontWeight.bold,
            color: AppColors.goldDark,
          ),
        ),
      ),
    );
  }

  Widget _textoIniciales(String iniciales) => Center(
        child: Text(
          iniciales,
          style: const TextStyle(
            fontFamily: 'Georgia',
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      );

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 48, color: AppColors.textGrey),
            const SizedBox(height: 12),
            Text(
              _controller.errorCarga ?? 'No se pudo cargar el inicio',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textGrey),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => _recargar(),
              child: const Text('Reintentar', style: TextStyle(color: AppColors.primaryGreen)),
            ),
          ],
        ),
      ),
    );
  }

  static String _iniciales(String nombre) {
    final partes = nombre.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (partes.isEmpty) return '?';
    if (partes.length == 1) return partes.first[0].toUpperCase();
    return (partes[0][0] + partes[1][0]).toUpperCase();
  }

  static bool _mismoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static const _diasCortos = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

  static String _diaCorto(DateTime dia) => _diasCortos[dia.weekday - 1];

  String _haceCuanto(DateTime fecha) {
    final diferencia = _controller.ahora.difference(fecha.toLocal());
    if (diferencia.inMinutes < 60) return 'Hace ${diferencia.inMinutes.clamp(1, 59)} min';
    if (diferencia.inHours < 24) return 'Hace ${diferencia.inHours} h';
    if (diferencia.inDays == 1) return 'Ayer';
    return 'Hace ${diferencia.inDays} días';
  }
}
