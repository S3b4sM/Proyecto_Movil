import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../controllers/tailor_clientes_controller.dart';
import '../../core/app_colors.dart';
import '../../core/app_error.dart';
import '../../core/app_tema.dart';
import '../../core/busqueda.dart';
import '../../core/formatos.dart';
import '../../models/cita.dart';
import '../../models/cliente.dart';
import '../../models/notificacion.dart';
import '../../models/pedido.dart';
import '../../models/recepcion.dart';
import '../../models/usuario.dart';
import '../../services/citas_service.dart';
import '../../services/cliente_service.dart';
import '../../services/recepcion_service.dart';
import '../../shared/widgets/campana_notificaciones.dart';
import '../../shared/widgets/estado_pedido_chip.dart';
import '../../shared/widgets/filtros_lista.dart';
import '../../shared/widgets/marca.dart';
import '../tailor/agenda/cita_sheets.dart';
import '../tailor/clients/cliente_detalle_view.dart';
import '../tailor/clients/cliente_form_sheet.dart';
import '../tailor/orders/nuevo_pedido_sheet.dart';
import '../tailor/orders/pedido_detalle_view.dart';
import 'caja_view.dart';
import 'entrega_sheet.dart';

/// "HOY": el mostrador de recepción. Resumen del día, buscador de
/// clientes y pedidos, accesos rápidos, la línea del día (citas y
/// entregas) y lo que está por atender. Se actualiza en tiempo real.
class RecepcionHoyView extends StatefulWidget {
  final String tallerId;
  final AppRole rol;
  final ValueChanged<Notificacion>? onNotificacion;

  /// Cambia de pestaña (1 Agenda, 2 Pedidos, 3 Clientes, 4 Chat).
  final ValueChanged<int>? onIrA;
  final ValueChanged<String>? onEscribirCliente;

  /// Abre "Mi Negocio" (perfil del taller, finanzas y cerrar sesión).
  final VoidCallback? onAbrirNegocio;

  const RecepcionHoyView({
    super.key,
    required this.tallerId,
    this.rol = AppRole.receptionist,
    this.onNotificacion,
    this.onIrA,
    this.onEscribirCliente,
    this.onAbrirNegocio,
  });

  @override
  State<RecepcionHoyView> createState() => _RecepcionHoyViewState();
}

class _RecepcionHoyViewState extends State<RecepcionHoyView> {
  final _recepcion = RecepcionService();
  final _citasService = CitasService();

  List<PedidoMostrador> _pedidos = [];
  List<Cita> _citasHoy = [];
  List<Cita> _porConfirmar = [];
  List<Cliente> _clientes = [];
  bool _cargando = true;
  String? _error;
  String _busqueda = '';

  RealtimeChannel? _canal;
  Timer? _recarga;

  static const _meses = [
    'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
    'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
  ];
  static const _dias = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

  @override
  void initState() {
    super.initState();
    _cargar();
    void programar() {
      _recarga?.cancel();
      _recarga = Timer(const Duration(milliseconds: 400), () => _cargar(silencioso: true));
    }

    PostgresChangeFilter delTaller() =>
        PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'taller_id', value: widget.tallerId);
    _canal = Supabase.instance.client
        .channel('mostrador-${widget.tallerId}')
        .onPostgresChanges(
            event: PostgresChangeEvent.all, schema: 'public', table: 'pedidos', filter: delTaller(), callback: (_) => programar())
        .onPostgresChanges(
            event: PostgresChangeEvent.all, schema: 'public', table: 'citas', filter: delTaller(), callback: (_) => programar())
        .subscribe();
  }

  @override
  void dispose() {
    _recarga?.cancel();
    final canal = _canal;
    if (canal != null) Supabase.instance.client.removeChannel(canal);
    super.dispose();
  }

  Future<void> _cargar({bool silencioso = false}) async {
    if (!silencioso) setState(() => _cargando = true);
    final hoy = DateTime.now();
    final inicio = DateTime(hoy.year, hoy.month, hoy.day);
    try {
      final r = await Future.wait([
        _recepcion.pedidosActivos(widget.tallerId),
        _citasService.delTaller(widget.tallerId, inicio, inicio.add(const Duration(days: 1))),
        _citasService.solicitudes(widget.tallerId),
        ClienteService().obtenerClientes(widget.tallerId),
      ]);
      if (!mounted) return;
      setState(() {
        _pedidos = r[0] as List<PedidoMostrador>;
        _citasHoy = [for (final c in r[1] as List<Cita>) if (c.activa) c];
        _porConfirmar = r[2] as List<Cita>;
        _clientes = r[3] as List<Cliente>;
        _error = null;
        _cargando = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = mensajeDeError(e);
          _cargando = false;
        });
      }
    }
  }

  // ---------------------------------------------------------------- datos

  bool _esHoy(DateTime? d) {
    final hoy = DateTime.now();
    return d != null && d.year == hoy.year && d.month == hoy.month && d.day == hoy.day;
  }

  List<PedidoMostrador> get _entregasHoy => [for (final p in _pedidos) if (_esHoy(p.pedido.fechaEntrega)) p];
  List<PedidoMostrador> get _listos => [for (final p in _pedidos) if (p.pedido.estado == EstadoPedido.terminado) p];
  List<PedidoMostrador> get _sinCotizar => [for (final p in _pedidos) if (p.sinCotizar) p];
  List<PedidoMostrador> get _conSaldo => [for (final p in _pedidos) if (p.saldo > 0 && !p.sinCotizar) p];
  double get _porCobrar => _conSaldo.fold(0, (s, p) => s + p.saldo);

  String _saludo() {
    final hora = DateTime.now().hour;
    if (hora < 12) return 'Buenos días';
    if (hora < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  String get _nombre {
    final completo =
        (Supabase.instance.client.auth.currentUser?.userMetadata?['full_name'] as String?)?.trim() ?? '';
    return completo.isEmpty ? '' : completo.split(RegExp(r'\s+')).first;
  }

  // -------------------------------------------------------------- acciones

  Future<void> _abrirPedido(String pedidoId) async {
    final p = _pedidos.where((x) => x.pedido.id == pedidoId).firstOrNull;
    if (p == null) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PedidoDetalleView(
        pedido: p.pedido,
        rol: widget.rol,
        onEscribirCliente: widget.onEscribirCliente,
      ),
    ));
    _cargar(silencioso: true);
  }

  Future<void> _entregar(PedidoMostrador p) async {
    final listo = await mostrarEntregarPedido(context, pedidoId: p.pedido.id, rol: widget.rol);
    if (listo == true) _cargar(silencioso: true);
  }

  Future<void> _nuevoPedido() async {
    final creado = await mostrarNuevoPedido(context, widget.tallerId);
    if (creado != null) _cargar(silencioso: true);
  }

  Future<void> _nuevoCliente() async {
    final controller = TailorClientesController(tallerId: widget.tallerId, rol: widget.rol);
    final cliente = await mostrarClienteForm(context, controller);
    controller.dispose();
    if (cliente != null) {
      _cargar(silencioso: true);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('${cliente.nombreCompleto} quedó registrado.')));
      }
    }
  }

  Future<void> _agendar() async {
    final cita = await mostrarAgendarCita(context, tallerId: widget.tallerId, dia: DateTime.now());
    if (cita != null) _cargar(silencioso: true);
  }

  void _abrirCaja() =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => CajaView(tallerId: widget.tallerId)));

  Future<void> _abrirCliente(Cliente cliente) async {
    final controller = TailorClientesController(tallerId: widget.tallerId, rol: widget.rol);
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ClienteDetalleView(
        cliente: cliente,
        clientesController: controller,
        onEscribirCliente: widget.onEscribirCliente,
      ),
    ));
    controller.dispose();
  }

  /// Lista de pedidos para elegir (cobrar, entregar, saldos...).
  void _lista(String titulo, List<PedidoMostrador> pedidos, {required bool entregar}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          children: [
            Text(titulo, style: AppTextos.titulo),
            const SizedBox(height: 14),
            if (pedidos.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text('Nada por aquí. ¡Todo al día!', textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textGrey)),
              ),
            for (final p in pedidos)
              _FilaPedido(
                p: p,
                onTap: () {
                  Navigator.pop(ctx);
                  entregar ? _entregar(p) : _abrirPedido(p.pedido.id);
                },
                accion: entregar && p.pedido.estado == EstadoPedido.terminado
                    ? TextButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          avisarPrendaLista(context, p.pedido);
                        },
                        child: const Text('AVISAR', style: TextStyle(letterSpacing: 1.2)),
                      )
                    : null,
              ),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final hoy = DateTime.now();
    final buscando = _busqueda.trim().isNotEmpty;

    return Scaffold(
      appBar: BarraMarca(
        izquierda: IconButton(
          tooltip: 'Caja del día',
          onPressed: _abrirCaja,
          icon: const Icon(Icons.point_of_sale_rounded, color: AppColors.musgo),
        ),
        acciones: [
          if (widget.onAbrirNegocio != null)
            IconButton(
              tooltip: 'Mi Negocio',
              onPressed: widget.onAbrirNegocio,
              icon: const Icon(Icons.storefront_outlined, color: AppColors.musgo),
            ),
          CampanaNotificaciones(onAbrir: (n) => widget.onNotificacion?.call(n)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _cargar(silencioso: true),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
          children: [
            Text(_nombre.isEmpty ? '${_saludo()}.' : '${_saludo()}, $_nombre.', style: AppTextos.titulo),
            const SizedBox(height: 6),
            Text('${_dias[hoy.weekday - 1]} ${hoy.day} de ${_meses[hoy.month - 1]} · mostrador'.toUpperCase(),
                style: AppTextos.etiquetaSuave),
            const SizedBox(height: 18),
            _Resumen(
              citas: _citasHoy.length,
              entregas: _entregasHoy.length,
              porCobrar: _porCobrar,
              cargando: _cargando,
              onCitas: () => widget.onIrA?.call(1),
              onEntregas: () => _lista('Entregas de hoy', _entregasHoy, entregar: true),
              onCobrar: () => _lista('Saldos por cobrar', _conSaldo, entregar: false),
            ),
            const SizedBox(height: 16),
            CampoBusqueda(
              hint: 'Buscar cliente, teléfono o pedido',
              onChanged: (t) => setState(() => _busqueda = t),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
            ],
            const SizedBox(height: 20),
            if (buscando)
              ..._resultados()
            else ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _Acceso(icono: Icons.add_rounded, texto: 'Pedido', onTap: _nuevoPedido),
                  _Acceso(icono: Icons.payments_outlined, texto: 'Cobrar',
                      onTap: () => _lista('¿A quién le cobras?', _conSaldo, entregar: false)),
                  _Acceso(icono: Icons.shopping_bag_outlined, texto: 'Entregar',
                      onTap: () => _lista('Listos para entregar', _listos, entregar: true)),
                  _Acceso(icono: Icons.calendar_month_outlined, texto: 'Agendar', onTap: _agendar),
                  _Acceso(icono: Icons.person_add_alt_rounded, texto: 'Cliente', onTap: _nuevoCliente),
                ],
              ),
              const SizedBox(height: 28),
              const TituloSeccion('Línea del día'),
              const SizedBox(height: 12),
              ..._lineaDelDia(),
              const SizedBox(height: 26),
              const TituloSeccion('Por atender'),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.45,
                children: [
                  _Pendiente(
                    numero: _sinCotizar.length,
                    texto: 'Solicitudes sin cotizar',
                    icono: Icons.request_quote_outlined,
                    onTap: () => _lista('Solicitudes sin cotizar', _sinCotizar, entregar: false),
                  ),
                  _Pendiente(
                    numero: _porConfirmar.length,
                    texto: 'Citas por confirmar',
                    icono: Icons.event_busy_outlined,
                    onTap: () => widget.onIrA?.call(1),
                  ),
                  _Pendiente(
                    numero: _listos.length,
                    texto: 'Prendas listas sin recoger',
                    icono: Icons.checkroom_outlined,
                    onTap: () => _lista('Listos para entregar', _listos, entregar: true),
                  ),
                  _Pendiente(
                    numero: _conSaldo.length,
                    texto: 'Saldos pendientes',
                    detalle: moneda(_porCobrar),
                    icono: Icons.account_balance_wallet_outlined,
                    onTap: () => _lista('Saldos por cobrar', _conSaldo, entregar: false),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _lineaDelDia() {
    if (_cargando && _citasHoy.isEmpty && _entregasHoy.isEmpty) {
      return const [Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator(strokeWidth: 2)))];
    }
    if (_citasHoy.isEmpty && _entregasHoy.isEmpty) {
      return [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(border: Border.all(color: AppColors.lino), borderRadius: BorderRadius.circular(14)),
          child: const Text('Hoy no hay citas ni entregas programadas.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.textGrey)),
        ),
      ];
    }
    return [
      for (final p in _entregasHoy)
        _ItemLinea(
          hora: 'HOY',
          titulo: p.pedido.encargo,
          detalle: '${p.pedido.clienteNombre ?? 'Cliente'} · entrega${p.saldo > 0 ? ' · debe ${moneda(p.saldo)}' : ''}',
          icono: Icons.shopping_bag_outlined,
          color: AppColors.warning,
          boton: 'ENTREGAR',
          onBoton: () => _entregar(p),
          onTap: () => _abrirPedido(p.pedido.id),
        ),
      for (final c in _citasHoy)
        _ItemLinea(
          hora: textoHora(c.inicio),
          titulo: c.clienteNombre ?? 'Cliente',
          detalle: '${c.tipo.etiqueta} · ${c.duracionMin} min${c.estado == EstadoCita.solicitada ? ' · por confirmar' : ''}',
          icono: c.tipo.icono,
          color: AppColors.musgo,
          boton: 'VER',
          onBoton: () async {
            final cambio = await mostrarDetalleCita(context, cita: c,
                onEscribir: widget.onEscribirCliente == null ? null : () => widget.onEscribirCliente!(c.clienteId));
            if (cambio == true) _cargar(silencioso: true);
          },
        ),
    ];
  }

  List<Widget> _resultados() {
    final clientes = [
      for (final c in _clientes)
        if (coincideBusqueda(_busqueda, [c.nombreCompleto, c.telefono, c.email])) c,
    ];
    final pedidos = [
      for (final p in _pedidos)
        if (coincideBusqueda(_busqueda, [p.pedido.encargo, p.pedido.clienteNombre, p.pedido.id.substring(0, 6)])) p,
    ];
    if (clientes.isEmpty && pedidos.isEmpty) {
      return [
        Text('Nada coincide con "${_busqueda.trim()}".', style: const TextStyle(color: AppColors.textGrey)),
      ];
    }
    return [
      if (clientes.isNotEmpty) ...[
        const TituloSeccion('Clientes'),
        const SizedBox(height: 8),
        for (final c in clientes.take(6))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundColor: AppColors.lino,
              child: Text(c.iniciales, style: const TextStyle(color: AppColors.musgo, fontWeight: FontWeight.w600)),
            ),
            title: Text(c.nombreCompleto),
            subtitle: Text(c.telefono ?? c.email ?? 'Sin contacto'),
            trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.salvia),
            onTap: () => _abrirCliente(c),
          ),
        const SizedBox(height: 14),
      ],
      if (pedidos.isNotEmpty) ...[
        const TituloSeccion('Pedidos activos'),
        const SizedBox(height: 8),
        for (final p in pedidos.take(8)) _FilaPedido(p: p, onTap: () => _abrirPedido(p.pedido.id)),
      ],
    ];
  }
}

/// Franja verde con el resumen del día.
class _Resumen extends StatelessWidget {
  final int citas;
  final int entregas;
  final double porCobrar;
  final bool cargando;
  final VoidCallback onCitas;
  final VoidCallback onEntregas;
  final VoidCallback onCobrar;

  const _Resumen({
    required this.citas,
    required this.entregas,
    required this.porCobrar,
    required this.cargando,
    required this.onCitas,
    required this.onEntregas,
    required this.onCobrar,
  });

  @override
  Widget build(BuildContext context) {
    Widget dato(String valor, String etiqueta, VoidCallback onTap) => Expanded(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  FittedBox(
                    child: Text(cargando ? '—' : valor,
                        style: AppTextos.titulo.copyWith(color: AppColors.marfil, fontSize: 30)),
                  ),
                  const SizedBox(height: 2),
                  Text(etiqueta, textAlign: TextAlign.center,
                      style: AppTextos.etiquetaSuave.copyWith(color: AppColors.eucalipto, fontSize: 9.5)),
                ],
              ),
            ),
          ),
        );
    Widget separador() => Container(width: 1, height: 42, color: AppColors.marfil.withValues(alpha: 0.15));
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(color: AppColors.musgo, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          dato('$citas', 'CITAS HOY', onCitas),
          separador(),
          dato('$entregas', 'ENTREGAS HOY', onEntregas),
          separador(),
          dato(moneda(porCobrar), 'POR COBRAR', onCobrar),
        ],
      ),
    );
  }
}

class _Acceso extends StatelessWidget {
  final IconData icono;
  final String texto;
  final VoidCallback onTap;

  const _Acceso({required this.icono, required this.texto, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(40),
      child: SizedBox(
        width: 62,
        child: Column(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: const BoxDecoration(color: AppColors.lino, shape: BoxShape.circle),
              child: Icon(icono, color: AppColors.musgo),
            ),
            const SizedBox(height: 7),
            Text(texto.toUpperCase(),
                maxLines: 1,
                style: AppTextos.etiquetaSuave.copyWith(fontSize: 8.5, color: AppColors.textDark, letterSpacing: 0.8)),
          ],
        ),
      ),
    );
  }
}

class _ItemLinea extends StatelessWidget {
  final String hora;
  final String titulo;
  final String detalle;
  final IconData icono;
  final Color color;
  final String boton;
  final VoidCallback onBoton;
  final VoidCallback? onTap;

  const _ItemLinea({
    required this.hora,
    required this.titulo,
    required this.detalle,
    required this.icono,
    required this.color,
    required this.boton,
    required this.onBoton,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 64,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(hora, style: AppTextos.subtitulo.copyWith(fontSize: 15, color: color)),
            ),
          ),
          Expanded(
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: onTap ?? onBoton,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border(left: BorderSide(color: color, width: 3)),
                  ),
                  child: Row(
                    children: [
                      Icon(icono, size: 20, color: color),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(titulo, maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text(detalle, maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
                          ],
                        ),
                      ),
                      TextButton(onPressed: onBoton, child: Text(boton, style: const TextStyle(letterSpacing: 1.1))),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pendiente extends StatelessWidget {
  final int numero;
  final String texto;
  final String? detalle;
  final IconData icono;
  final VoidCallback onTap;

  const _Pendiente({required this.numero, required this.texto, this.detalle, required this.icono, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final hay = numero > 0;
    return Material(
      color: hay ? AppColors.lino : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.lino),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('$numero', style: AppTextos.titulo.copyWith(fontSize: 30, color: hay ? AppColors.musgo : AppColors.niebla)),
                  const Spacer(),
                  Icon(icono, color: hay ? AppColors.bosque : AppColors.niebla),
                ],
              ),
              const Spacer(),
              Text(texto, maxLines: 2, style: const TextStyle(fontSize: 12.5, height: 1.25, color: AppColors.textDark)),
              if (detalle != null && hay)
                Text(detalle!, style: AppTextos.etiquetaSuave.copyWith(fontSize: 9.5, color: AppColors.bosque)),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilaPedido extends StatelessWidget {
  final PedidoMostrador p;
  final VoidCallback onTap;
  final Widget? accion;

  const _FilaPedido({required this.p, required this.onTap, this.accion});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.lino),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.pedido.encargo, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(p.pedido.clienteNombre ?? 'Cliente',
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          EstadoPedidoChip(estado: p.pedido.estado),
                          if (p.saldo > 0) ...[
                            const SizedBox(width: 10),
                            Text('DEBE ${moneda(p.saldo)}',
                                style: AppTextos.etiquetaSuave.copyWith(fontSize: 9.5, color: AppColors.warning)),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                ?accion,
                const Icon(Icons.chevron_right_rounded, color: AppColors.salvia),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
