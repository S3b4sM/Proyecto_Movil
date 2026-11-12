import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/app_colors.dart';
import '../../../core/app_error.dart';
import '../../../core/app_tema.dart';
import '../../../models/cita.dart';
import '../../../models/pedido.dart';
import '../../../models/recepcion.dart';
import '../../../models/usuario.dart';
import '../../../services/citas_service.dart';
import '../../../services/pedido_service.dart';
import '../../recepcion/selector_sastre.dart';
import '../orders/pedido_detalle_view.dart';
import 'cita_sheets.dart';

const _meses = [
  'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
  'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
];

/// Agenda del taller: calendario del mes con puntos en los días que tienen
/// citas o entregas, las solicitudes de cita por confirmar y lo del día
/// elegido. Las citas se actualizan en tiempo real.
class AgendaView extends StatefulWidget {
  final String tallerId;
  final AppRole rol;

  /// Abre el chat con un cliente (desde una cita).
  final ValueChanged<String>? onEscribirCliente;

  const AgendaView({super.key, required this.tallerId, this.rol = AppRole.tailor, this.onEscribirCliente});

  @override
  State<AgendaView> createState() => _AgendaViewState();
}

class _AgendaViewState extends State<AgendaView> {
  final _citasService = CitasService();
  final _pedidoService = PedidoService();

  late DateTime _mes = DateTime(DateTime.now().year, DateTime.now().month);
  late DateTime _dia = _soloFecha(DateTime.now());

  List<Cita> _citas = [];

  /// Filtro por sastre (null = todo el taller).
  String? _sastre;

  List<Cita> get _citasVisibles => [for (final c in _citas) if (_sastre == null || c.sastreId == _sastre) c];
  List<Pedido> get _entregasVisibles =>
      [for (final p in _entregas) if (_sastre == null || p.sastreId == _sastre) p];
  List<Cita> _solicitudes = [];
  List<Pedido> _entregas = [];
  bool _cargando = true;
  String? _error;
  RealtimeChannel? _canal;
  Timer? _recarga;

  static DateTime _soloFecha(DateTime d) => DateTime(d.year, d.month, d.day);
  static bool _mismoDia(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  void initState() {
    super.initState();
    _cargar();
    _canal = Supabase.instance.client
        .channel('agenda-${widget.tallerId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'citas',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'taller_id', value: widget.tallerId),
          callback: (_) {
            _recarga?.cancel();
            _recarga = Timer(const Duration(milliseconds: 300), () => _cargar(silencioso: true));
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    _recarga?.cancel();
    final canal = _canal;
    if (canal != null) Supabase.instance.client.removeChannel(canal);
    super.dispose();
  }

  /// Rango que cubre la cuadrícula del mes (incluye días del mes vecino).
  (DateTime, DateTime) get _rango {
    final primero = DateTime(_mes.year, _mes.month);
    final inicio = primero.subtract(Duration(days: primero.weekday - 1));
    return (inicio, inicio.add(const Duration(days: 42)));
  }

  Future<void> _cargar({bool silencioso = false}) async {
    if (!silencioso) setState(() => _cargando = true);
    final (desde, hasta) = _rango;
    try {
      final resultados = await Future.wait([
        _citasService.delTaller(widget.tallerId, desde, hasta),
        _citasService.solicitudes(widget.tallerId),
        _pedidoService.conEntregaEntre(widget.tallerId, desde, hasta),
      ]);
      if (!mounted) return;
      setState(() {
        _citas = resultados[0] as List<Cita>;
        _solicitudes = resultados[1] as List<Cita>;
        _entregas = resultados[2] as List<Pedido>;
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

  void _cambiarMes(int delta) {
    setState(() => _mes = DateTime(_mes.year, _mes.month + delta));
    _cargar();
  }

  void _irAHoy() {
    final hoy = DateTime.now();
    final mesHoy = DateTime(hoy.year, hoy.month);
    setState(() => _dia = _soloFecha(hoy));
    if (mesHoy != _mes) {
      setState(() => _mes = mesHoy);
      _cargar();
    }
  }

  Future<void> _agendar() async {
    final cita = await mostrarAgendarCita(context, tallerId: widget.tallerId, dia: _dia);
    if (cita != null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cita agendada. El cliente recibe la notificación.')));
      }
      _cargar(silencioso: true);
    }
  }

  Future<void> _abrirCita(Cita cita) async {
    final cambio = await mostrarDetalleCita(
      context,
      cita: cita,
      onEscribir: widget.onEscribirCliente == null ? null : () => widget.onEscribirCliente!(cita.clienteId),
      onVerPedido: cita.pedidoId == null ? null : () => _abrirPedido(cita.pedidoId!),
    );
    if (cambio == true) _cargar(silencioso: true);
  }

  Future<void> _abrirPedido(String pedidoId) async {
    try {
      final pedido = await _pedidoService.obtenerPedido(pedidoId);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => PedidoDetalleView(pedido: pedido, rol: widget.rol)),
      );
      _cargar(silencioso: true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mensajeDeError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final citasDelDia = [for (final c in _citasVisibles) if (c.esDelDia(_dia)) c];
    final entregasDelDia = [
      for (final p in _entregasVisibles) if (p.fechaEntrega != null && _mismoDia(p.fechaEntrega!, _dia)) p,
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Agenda'),
        actions: [
          TextButton(onPressed: _irAHoy, child: const Text('HOY', style: TextStyle(letterSpacing: 1.4))),
          const SizedBox(width: 6),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _cargar(silencioso: true),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            _Calendario(
              mes: _mes,
              seleccionado: _dia,
              diasConCita: {for (final c in _citasVisibles) if (c.activa) _soloFecha(c.inicio)},
              diasConEntrega: {for (final p in _entregasVisibles) if (p.fechaEntrega != null) _soloFecha(p.fechaEntrega!)},
              onDia: (d) {
                setState(() => _dia = d);
                // Un día del mes vecino lleva a ese mes
                if (d.month != _mes.month || d.year != _mes.year) {
                  setState(() => _mes = DateTime(d.year, d.month));
                  _cargar();
                }
              },
              onMes: _cambiarMes,
            ),
            const SizedBox(height: 10),
            const _Leyenda(),
            const SizedBox(height: 12),
            _FiltroSastre(
              tallerId: widget.tallerId,
              valor: _sastre,
              onCambio: (s) => setState(() => _sastre = s),
            ),
            if (_cargando) const LinearProgressIndicator(minHeight: 2),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
            ],
            if (_solicitudes.isNotEmpty) ...[
              const SizedBox(height: 22),
              _Solicitudes(solicitudes: _solicitudes, onTap: _abrirCita),
            ],
            const SizedBox(height: 22),
            Text('AGENDA DEL ${_dia.day} DE ${_meses[_dia.month - 1].toUpperCase()}', style: AppTextos.etiqueta),
            const SizedBox(height: 12),
            if (citasDelDia.isEmpty && entregasDelDia.isEmpty)
              const _DiaLibre()
            else ...[
              for (final c in citasDelDia) _FilaCita(cita: c, onTap: () => _abrirCita(c)),
              for (final p in entregasDelDia) _FilaEntrega(pedido: p, onTap: () => _abrirPedido(p.id)),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
          child: FilledButton.icon(
            onPressed: _agendar,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            icon: const Icon(Icons.add_rounded),
            label: const Text('AGENDAR CITA', style: TextStyle(letterSpacing: 1.6)),
          ),
        ),
      ),
    );
  }
}

/// Cuadrícula del mes (lunes a domingo).
class _Calendario extends StatelessWidget {
  final DateTime mes;
  final DateTime seleccionado;
  final Set<DateTime> diasConCita;
  final Set<DateTime> diasConEntrega;
  final ValueChanged<DateTime> onDia;
  final ValueChanged<int> onMes;

  const _Calendario({
    required this.mes,
    required this.seleccionado,
    required this.diasConCita,
    required this.diasConEntrega,
    required this.onDia,
    required this.onMes,
  });

  @override
  Widget build(BuildContext context) {
    final primero = DateTime(mes.year, mes.month);
    final inicio = primero.subtract(Duration(days: primero.weekday - 1));
    final hoy = DateTime.now();
    bool igual(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text('${_meses[mes.month - 1]} ${mes.year}', style: AppTextos.titulo.copyWith(fontSize: 26)),
            ),
            IconButton(tooltip: 'Mes anterior', onPressed: () => onMes(-1), icon: const Icon(Icons.chevron_left_rounded)),
            IconButton(tooltip: 'Mes siguiente', onPressed: () => onMes(1), icon: const Icon(Icons.chevron_right_rounded)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final (i, d) in ['L', 'M', 'M', 'J', 'V', 'S', 'D'].indexed)
              Expanded(
                child: Center(
                  child: Text(
                    d,
                    style: AppTextos.etiquetaSuave.copyWith(color: i >= 5 ? AppColors.salvia : AppColors.textGrey),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var semana = 0; semana < 6; semana++)
          Row(
            children: [
              for (var d = 0; d < 7; d++)
                Expanded(
                  child: Builder(builder: (context) {
                    final dia = DateTime(inicio.year, inicio.month, inicio.day + semana * 7 + d);
                    final delMes = dia.month == mes.month;
                    final elegido = igual(dia, seleccionado);
                    final esHoy = igual(dia, hoy);
                    final cita = diasConCita.contains(dia);
                    final entrega = diasConEntrega.contains(dia);
                    return InkWell(
                      onTap: () => onDia(dia),
                      customBorder: const CircleBorder(),
                      child: SizedBox(
                        height: 48,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: elegido ? AppColors.musgo : Colors.transparent,
                                border: esHoy && !elegido ? Border.all(color: AppColors.musgo) : null,
                              ),
                              child: Text(
                                '${dia.day}',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: elegido || esHoy ? FontWeight.w600 : FontWeight.w400,
                                  color: elegido
                                      ? AppColors.marfil
                                      : delMes
                                          ? AppColors.textDark
                                          : AppColors.niebla,
                                ),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (cita) const _Punto(AppColors.musgo),
                                if (cita && entrega) const SizedBox(width: 3),
                                if (entrega) const _Punto(AppColors.warning),
                                if (!cita && !entrega) const SizedBox(height: 5),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
            ],
          ),
      ],
    );
  }
}

class _Punto extends StatelessWidget {
  final Color color;
  const _Punto(this.color);

  @override
  Widget build(BuildContext context) =>
      Container(width: 5, height: 5, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
}

class _Leyenda extends StatelessWidget {
  const _Leyenda();

  @override
  Widget build(BuildContext context) {
    Widget item(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
          _Punto(c),
          const SizedBox(width: 6),
          Text(t, style: AppTextos.etiquetaSuave.copyWith(fontSize: 9.5)),
        ]);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [item(AppColors.musgo, 'CITAS'), const SizedBox(width: 18), item(AppColors.warning, 'ENTREGAS')],
    );
  }
}

/// Citas que pidieron los clientes y esperan confirmación.
class _Solicitudes extends StatelessWidget {
  final List<Cita> solicitudes;
  final ValueChanged<Cita> onTap;

  const _Solicitudes({required this.solicitudes, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.musgo, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            solicitudes.length == 1 ? '1 SOLICITUD DE CITA' : '${solicitudes.length} SOLICITUDES DE CITA',
            style: AppTextos.etiqueta.copyWith(color: AppColors.marfil),
          ),
          const SizedBox(height: 10),
          for (final c in solicitudes)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: AppColors.marfil.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                child: ListTile(
                  onTap: () => onTap(c),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  leading: Icon(c.tipo.icono, color: AppColors.marfil),
                  title: Text(c.clienteNombre ?? 'Cliente',
                      style: const TextStyle(color: AppColors.marfil, fontWeight: FontWeight.w600)),
                  subtitle: Text('${c.tipo.etiqueta} · ${textoFechaHora(c.inicio)}',
                      style: const TextStyle(color: AppColors.eucalipto, fontSize: 12.5)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.marfil),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FilaCita extends StatelessWidget {
  final Cita cita;
  final VoidCallback onTap;

  const _FilaCita({required this.cita, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cancelada = cita.estado == EstadoCita.cancelada;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 62,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                textoHora(cita.inicio),
                style: AppTextos.subtitulo.copyWith(fontSize: 17, color: cancelada ? AppColors.textGrey : AppColors.musgo),
              ),
            ),
          ),
          Expanded(
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.lino),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: const BoxDecoration(color: AppColors.lino, shape: BoxShape.circle),
                        child: Icon(cita.tipo.icono, size: 18, color: AppColors.musgo),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cita.clienteNombre ?? 'Cliente',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.textDark,
                                decoration: cancelada ? TextDecoration.lineThrough : null,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text('${cita.tipo.etiqueta} · ${cita.duracionMin} min',
                                style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey)),
                          ],
                        ),
                      ),
                      ChipEstadoCita(estado: cita.estado),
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

class _FilaEntrega extends StatelessWidget {
  final Pedido pedido;
  final VoidCallback onTap;

  const _FilaEntrega({required this.pedido, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(
            width: 62,
            child: Padding(
              padding: EdgeInsets.only(top: 16),
              child: Text('ENTREGA', style: TextStyle(fontSize: 9.5, letterSpacing: 1.2, color: AppColors.warning)),
            ),
          ),
          Expanded(
            child: Material(
              color: AppColors.warningLight,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Icon(Icons.shopping_bag_outlined, color: AppColors.warning),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(pedido.encargo,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textDark)),
                            const SizedBox(height: 2),
                            Text('${pedido.clienteNombre ?? 'Cliente'} · ${pedido.estado.valor}',
                                style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey)),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: AppColors.warning),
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

class _DiaLibre extends StatelessWidget {
  const _DiaLibre();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.lino),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Column(
        children: [
          Icon(Icons.event_available_outlined, color: AppColors.salvia, size: 30),
          SizedBox(height: 8),
          Text('Día libre', style: AppTextos.subtitulo),
          SizedBox(height: 2),
          Text('No hay citas ni entregas. Agenda una toma de medidas o una prueba.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.textGrey)),
        ],
      ),
    );
  }
}

/// Chips para ver la agenda de todo el taller o de un sastre.
class _FiltroSastre extends StatelessWidget {
  final String tallerId;
  final String? valor;
  final ValueChanged<String?> onCambio;

  const _FiltroSastre({required this.tallerId, required this.valor, required this.onCambio});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MiembroTaller>>(
      future: equipoDelTaller(tallerId),
      builder: (context, snapshot) {
        final equipo = [
          for (final m in snapshot.data ?? const <MiembroTaller>[])
            if (m.rol != AppRole.receptionist) m,
        ];
        if (equipo.length < 2) return const SizedBox.shrink();
        Widget chip(String texto, String? id) {
          final elegido = valor == id;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(texto),
              selected: elegido,
              showCheckmark: false,
              selectedColor: AppColors.musgo,
              labelStyle: TextStyle(color: elegido ? AppColors.marfil : AppColors.textDark),
              onSelected: (_) => onCambio(id),
            ),
          );
        }

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              chip('Todo el taller', null),
              for (final m in equipo) chip(m.nombreCorto, m.usuarioId),
            ],
          ),
        );
      },
    );
  }
}
