import 'package:flutter/material.dart';
import '../../../core/app_colors.dart';
import '../../../core/app_error.dart';
import '../../../core/app_tema.dart';
import '../../../core/formatos.dart';
import '../../../models/cita.dart';
import '../../../models/cliente.dart';
import '../../../models/taller.dart';
import '../../../services/citas_service.dart';
import '../../../services/cliente_service.dart';
import '../../recepcion/selector_sastre.dart';

/// "3:30 p. m."
String textoHora(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'a. m.' : 'p. m.'}';
}

/// "17 nov · 3:30 p. m."
String textoFechaHora(DateTime d) => '${fechaCorta(d)} · ${textoHora(d)}';

/// Estado de la cita en mayúsculas pequeñas con su color.
class ChipEstadoCita extends StatelessWidget {
  final EstadoCita estado;

  const ChipEstadoCita({super.key, required this.estado});

  @override
  Widget build(BuildContext context) {
    final (color, fondo) = switch (estado) {
      EstadoCita.solicitada => (AppColors.warning, AppColors.warningLight),
      EstadoCita.confirmada => (AppColors.success, AppColors.successLight),
      EstadoCita.realizada => (AppColors.info, AppColors.infoLight),
      EstadoCita.cancelada => (AppColors.danger, AppColors.dangerLight),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(8)),
      child: Text(
        estado.etiqueta.toUpperCase(),
        style: TextStyle(fontSize: 9.5, letterSpacing: 1, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
}

Future<T?> _hoja<T>(BuildContext context, Widget Function(BuildContext) builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: SafeArea(child: builder(ctx)),
    ),
  );
}

Widget _asa() => Center(
      child: Container(
        width: 40,
        height: 4,
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(color: AppColors.niebla, borderRadius: BorderRadius.circular(2)),
      ),
    );

// =====================================================================
// AGENDAR (taller)
// =====================================================================

/// El taller agenda una cita con uno de sus clientes. Devuelve la cita.
Future<Cita?> mostrarAgendarCita(BuildContext context, {required String tallerId, required DateTime dia}) =>
    _hoja<Cita>(context, (_) => _AgendarCita(tallerId: tallerId, dia: dia));

class _AgendarCita extends StatefulWidget {
  final String tallerId;
  final DateTime dia;

  const _AgendarCita({required this.tallerId, required this.dia});

  @override
  State<_AgendarCita> createState() => _AgendarCitaState();
}

class _AgendarCitaState extends State<_AgendarCita> {
  late final Future<List<Cliente>> _clientes = ClienteService().obtenerClientes(widget.tallerId);
  final _notas = TextEditingController();
  String? _clienteId;
  TipoCita _tipo = TipoCita.medidas;
  late DateTime _fecha = widget.dia;
  TimeOfDay _hora = const TimeOfDay(hour: 10, minute: 0);
  int _duracion = 30;
  String? _sastreId;
  bool _guardando = false;

  @override
  void dispose() {
    _notas.dispose();
    super.dispose();
  }

  DateTime get _inicio => DateTime(_fecha.year, _fecha.month, _fecha.day, _hora.hour, _hora.minute);

  Future<void> _elegirFecha() async {
    final hoy = DateTime.now();
    final fecha = await showDatePicker(
      context: context,
      initialDate: _fecha.isBefore(DateTime(hoy.year, hoy.month, hoy.day)) ? hoy : _fecha,
      firstDate: DateTime(hoy.year, hoy.month, hoy.day),
      lastDate: DateTime(hoy.year + 1, hoy.month, hoy.day),
    );
    if (fecha != null) setState(() => _fecha = fecha);
  }

  Future<void> _elegirHora() async {
    final hora = await showTimePicker(context: context, initialTime: _hora);
    if (hora != null) setState(() => _hora = hora);
  }

  Future<void> _guardar() async {
    if (_clienteId == null || _guardando) return;
    if (_inicio.isBefore(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Elige una hora que no haya pasado.')));
      return;
    }
    setState(() => _guardando = true);
    final navigator = Navigator.of(context);
    try {
      final cita = await CitasService().agendar(
        tallerId: widget.tallerId,
        clienteId: _clienteId!,
        tipo: _tipo,
        inicio: _inicio,
        duracionMin: _duracion,
        notas: _notas.text,
        sastreId: _sastreId,
      );
      navigator.pop(cita);
    } catch (e) {
      if (mounted) {
        setState(() => _guardando = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(mensajeDeError(e)), backgroundColor: AppColors.error));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _asa(),
          const Text('Agendar cita', style: AppTextos.titulo),
          const SizedBox(height: 4),
          const Text('El cliente recibe una notificación al instante.', style: TextStyle(color: AppColors.textGrey)),
          const SizedBox(height: 18),
          const Text('CLIENTE', style: AppTextos.etiquetaSuave),
          const SizedBox(height: 6),
          FutureBuilder<List<Cliente>>(
            future: _clientes,
            builder: (context, snapshot) {
              if (snapshot.hasError) return Text(mensajeDeError(snapshot.error!));
              final clientes = snapshot.data;
              if (clientes == null) return const LinearProgressIndicator(minHeight: 2);
              if (clientes.isEmpty) {
                return const Text('Aún no tienes clientes registrados.', style: TextStyle(color: AppColors.textGrey));
              }
              return DropdownButtonFormField<String>(
                initialValue: _clienteId,
                isExpanded: true,
                hint: const Text('Elige el cliente'),
                decoration: const InputDecoration(prefixIcon: Icon(Icons.person_outline_rounded)),
                items: [
                  for (final c in clientes) DropdownMenuItem(value: c.id, child: Text(c.nombreCompleto)),
                ],
                onChanged: (v) => setState(() => _clienteId = v),
              );
            },
          ),
          const SizedBox(height: 18),
          const Text('TIPO DE CITA', style: AppTextos.etiquetaSuave),
          const SizedBox(height: 8),
          _SelectorTipo(tipo: _tipo, onCambio: (t) => setState(() => _tipo = t)),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _Campo(
                  etiqueta: 'DÍA',
                  valor: fechaLarga(_fecha),
                  icono: Icons.event_outlined,
                  onTap: _elegirFecha,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Campo(
                  etiqueta: 'HORA',
                  valor: textoHora(_inicio),
                  icono: Icons.schedule_rounded,
                  onTap: _elegirHora,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Text('DURACIÓN', style: AppTextos.etiquetaSuave),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final m in const [15, 30, 45, 60, 90])
                ChoiceChip(
                  label: Text(m < 60 ? '$m min' : '${m ~/ 60} h${m % 60 == 0 ? '' : ' ${m % 60}'}'),
                  selected: _duracion == m,
                  showCheckmark: false,
                  selectedColor: AppColors.musgo,
                  labelStyle: TextStyle(color: _duracion == m ? AppColors.marfil : AppColors.textDark),
                  onSelected: (_) => setState(() => _duracion = m),
                ),
            ],
          ),
          const SizedBox(height: 18),
          SelectorSastre(
            tallerId: widget.tallerId,
            valor: _sastreId,
            etiqueta: 'Quién atiende (opcional)',
            onCambio: (s) => setState(() => _sastreId = s),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _notas,
            maxLines: 2,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Notas (opcional): traer la tela, zapatos para la prueba...'),
          ),
          const SizedBox(height: 6),
          FilledButton(
            onPressed: _clienteId == null || _guardando ? null : _guardar,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            child: _guardando
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.marfil))
                : const Text('AGENDAR', style: TextStyle(letterSpacing: 1.6)),
          ),
        ],
      ),
    );
  }
}

class _SelectorTipo extends StatelessWidget {
  final TipoCita tipo;
  final ValueChanged<TipoCita> onCambio;
  final List<TipoCita> opciones;

  const _SelectorTipo({required this.tipo, required this.onCambio, this.opciones = TipoCita.values});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final t in opciones)
          ChoiceChip(
            avatar: Icon(t.icono, size: 16, color: t == tipo ? AppColors.marfil : AppColors.musgo),
            label: Text(t.etiqueta),
            selected: t == tipo,
            showCheckmark: false,
            selectedColor: AppColors.musgo,
            labelStyle: TextStyle(color: t == tipo ? AppColors.marfil : AppColors.textDark),
            onSelected: (_) => onCambio(t),
          ),
      ],
    );
  }
}

class _Campo extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final IconData icono;
  final VoidCallback onTap;

  const _Campo({required this.etiqueta, required this.valor, required this.icono, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.lino),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(etiqueta, style: AppTextos.etiquetaSuave.copyWith(fontSize: 9.5)),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(icono, size: 16, color: AppColors.musgo),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(valor, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textDark)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================================
// DETALLE (taller)
// =====================================================================

/// Detalle de una cita con sus acciones. Devuelve true si cambió algo.
Future<bool?> mostrarDetalleCita(
  BuildContext context, {
  required Cita cita,
  VoidCallback? onEscribir,
  VoidCallback? onVerPedido,
}) =>
    _hoja<bool>(context, (_) => _DetalleCita(cita: cita, onEscribir: onEscribir, onVerPedido: onVerPedido));

class _DetalleCita extends StatefulWidget {
  final Cita cita;
  final VoidCallback? onEscribir;
  final VoidCallback? onVerPedido;

  const _DetalleCita({required this.cita, this.onEscribir, this.onVerPedido});

  @override
  State<_DetalleCita> createState() => _DetalleCitaState();
}

class _DetalleCitaState extends State<_DetalleCita> {
  final _servicio = CitasService();
  bool _procesando = false;

  Future<void> _hacer(Future<void> Function() accion, String exito) async {
    setState(() => _procesando = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await accion();
      messenger.showSnackBar(SnackBar(content: Text(exito)));
      navigator.pop(true);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(mensajeDeError(e)), backgroundColor: AppColors.error));
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _reprogramar() async {
    final c = widget.cita;
    final hoy = DateTime.now();
    final fecha = await showDatePicker(
      context: context,
      initialDate: c.inicio.isBefore(hoy) ? hoy : c.inicio,
      firstDate: DateTime(hoy.year, hoy.month, hoy.day),
      lastDate: DateTime(hoy.year + 1, hoy.month, hoy.day),
      helpText: 'Nuevo día de la cita',
    );
    if (fecha == null || !mounted) return;
    final hora = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(c.inicio));
    if (hora == null) return;
    final nuevo = DateTime(fecha.year, fecha.month, fecha.day, hora.hour, hora.minute);
    await _hacer(() => _servicio.reprogramar(c.id, nuevo), 'Cita movida al ${textoFechaHora(nuevo)}');
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.cita;
    final pasada = c.inicio.isBefore(DateTime.now());
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _asa(),
          Row(
            children: [
              Expanded(child: Text(c.tipo.etiqueta, style: AppTextos.titulo)),
              ChipEstadoCita(estado: c.estado),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${fechaLarga(c.inicio)} · ${textoHora(c.inicio)} a ${textoHora(c.fin)}'.toUpperCase(),
            style: AppTextos.etiquetaSuave,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.lino.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Icon(Icons.person_outline_rounded, size: 18, color: AppColors.musgo),
                  const SizedBox(width: 8),
                  Text(c.clienteNombre ?? 'Cliente', style: const TextStyle(fontWeight: FontWeight.w600)),
                ]),
                if (c.creadaPorCliente) ...[
                  const SizedBox(height: 6),
                  const Text('La pidió el cliente desde la app.', style: TextStyle(fontSize: 12.5, color: AppColors.textGrey)),
                ],
                if ((c.notas ?? '').isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(c.notas!, style: const TextStyle(height: 1.4)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (c.estado == EstadoCita.solicitada)
            FilledButton.icon(
              onPressed: _procesando ? null : () => _hacer(() => _servicio.cambiarEstado(c.id, EstadoCita.confirmada), 'Cita confirmada. El cliente ya lo sabe.'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              icon: const Icon(Icons.check_rounded),
              label: const Text('CONFIRMAR CITA', style: TextStyle(letterSpacing: 1.4)),
            ),
          if (c.estado == EstadoCita.confirmada && pasada)
            FilledButton.icon(
              onPressed: _procesando ? null : () => _hacer(() => _servicio.cambiarEstado(c.id, EstadoCita.realizada), 'Cita marcada como realizada'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              icon: const Icon(Icons.task_alt_rounded),
              label: const Text('MARCAR COMO REALIZADA', style: TextStyle(letterSpacing: 1.4)),
            ),
          const SizedBox(height: 8),
          if (c.activa)
            OutlinedButton.icon(
              onPressed: _procesando ? null : _reprogramar,
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              icon: const Icon(Icons.edit_calendar_outlined),
              label: const Text('CAMBIAR DÍA U HORA'),
            ),
          if (widget.onEscribir != null) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                widget.onEscribir!();
              },
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              icon: const Icon(Icons.chat_bubble_outline_rounded),
              label: const Text('ESCRIBIR AL CLIENTE'),
            ),
          ],
          if (widget.onVerPedido != null) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                widget.onVerPedido!();
              },
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('VER EL PEDIDO'),
            ),
          ],
          if (c.activa) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: _procesando
                  ? null
                  : () => _hacer(
                        () => _servicio.cambiarEstado(c.id, EstadoCita.cancelada),
                        c.estado == EstadoCita.solicitada ? 'Solicitud rechazada' : 'Cita cancelada',
                      ),
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              child: Text(c.estado == EstadoCita.solicitada ? 'RECHAZAR SOLICITUD' : 'CANCELAR CITA'),
            ),
          ],
        ],
      ),
    );
  }
}

// =====================================================================
// PEDIR CITA (cliente)
// =====================================================================

/// El cliente pide una cita a un taller, en un día que el taller abre y a
/// una hora dentro de su horario. Devuelve true si la envió.
Future<bool?> mostrarSolicitarCita(BuildContext context, {required Taller taller}) =>
    _hoja<bool>(context, (_) => _SolicitarCita(taller: taller));

class _SolicitarCita extends StatefulWidget {
  final Taller taller;

  const _SolicitarCita({required this.taller});

  @override
  State<_SolicitarCita> createState() => _SolicitarCitaState();
}

class _SolicitarCitaState extends State<_SolicitarCita> {
  final _notas = TextEditingController();
  TipoCita _tipo = TipoCita.medidas;
  DateTime? _fecha;
  DateTime? _inicio;
  bool _enviando = false;

  HorarioTaller get _horario => widget.taller.horario;

  @override
  void dispose() {
    _notas.dispose();
    super.dispose();
  }

  /// Días que el taller abre (si no publicó horario, todos).
  bool _abre(DateTime dia) => !_horario.configurado || _horario.delDia(dia) != null;

  /// Horas cada 30 minutos dentro del horario de ese día (o de 8 a 18).
  List<DateTime> _horas(DateTime dia) {
    final franja = _horario.delDia(dia);
    int minutos(String hhmm) {
      final p = hhmm.split(':');
      return int.parse(p[0]) * 60 + int.parse(p[1]);
    }

    final abre = franja == null ? 8 * 60 : minutos(franja.abre);
    final cierra = franja == null ? 18 * 60 : minutos(franja.cierra);
    final ahora = DateTime.now();
    return [
      for (var m = abre; m + 30 <= cierra; m += 30)
        if (DateTime(dia.year, dia.month, dia.day, m ~/ 60, m % 60).isAfter(ahora.add(const Duration(hours: 1))))
          DateTime(dia.year, dia.month, dia.day, m ~/ 60, m % 60),
    ];
  }

  Future<void> _elegirFecha() async {
    final hoy = DateTime.now();
    var inicial = DateTime(hoy.year, hoy.month, hoy.day);
    for (var i = 0; i < 14 && !_abre(inicial); i++) {
      inicial = inicial.add(const Duration(days: 1));
    }
    final fecha = await showDatePicker(
      context: context,
      initialDate: _fecha ?? inicial,
      firstDate: DateTime(hoy.year, hoy.month, hoy.day),
      lastDate: DateTime(hoy.year, hoy.month + 3, hoy.day),
      selectableDayPredicate: _abre,
      helpText: 'Días en que abre el taller',
    );
    if (fecha != null) {
      setState(() {
        _fecha = fecha;
        _inicio = null;
      });
    }
  }

  Future<void> _enviar() async {
    final inicio = _inicio;
    if (inicio == null || _enviando) return;
    setState(() => _enviando = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await CitasService().solicitar(tallerId: widget.taller.id, tipo: _tipo, inicio: inicio, notas: _notas.text);
      messenger.showSnackBar(SnackBar(
        content: Text('Solicitud enviada. ${widget.taller.name} te confirmará la cita.'),
      ));
      navigator.pop(true);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(mensajeDeError(e)), backgroundColor: AppColors.error));
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fecha = _fecha;
    final horas = fecha == null ? const <DateTime>[] : _horas(fecha);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _asa(),
          const Text('Pedir una cita', style: AppTextos.titulo),
          const SizedBox(height: 4),
          Text('${widget.taller.name} confirmará tu cita y te llegará una notificación.',
              style: const TextStyle(color: AppColors.textGrey)),
          const SizedBox(height: 18),
          const Text('¿PARA QUÉ?', style: AppTextos.etiquetaSuave),
          const SizedBox(height: 8),
          _SelectorTipo(
            tipo: _tipo,
            opciones: const [TipoCita.medidas, TipoCita.prueba, TipoCita.otra],
            onCambio: (t) => setState(() => _tipo = t),
          ),
          const SizedBox(height: 18),
          _Campo(
            etiqueta: 'DÍA',
            valor: fecha == null ? 'Elige el día' : fechaLarga(fecha),
            icono: Icons.event_outlined,
            onTap: _elegirFecha,
          ),
          if (fecha != null) ...[
            const SizedBox(height: 18),
            const Text('HORA', style: AppTextos.etiquetaSuave),
            const SizedBox(height: 8),
            if (horas.isEmpty)
              const Text('No quedan horas libres ese día. Elige otro.', style: TextStyle(color: AppColors.textGrey))
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final h in horas)
                    ChoiceChip(
                      label: Text(textoHora(h)),
                      selected: _inicio == h,
                      showCheckmark: false,
                      selectedColor: AppColors.musgo,
                      labelStyle: TextStyle(color: _inicio == h ? AppColors.marfil : AppColors.textDark),
                      onSelected: (_) => setState(() => _inicio = h),
                    ),
                ],
              ),
          ],
          const SizedBox(height: 18),
          TextField(
            controller: _notas,
            maxLines: 2,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Cuéntale al taller qué necesitas (opcional)'),
          ),
          const SizedBox(height: 6),
          FilledButton(
            onPressed: _inicio == null || _enviando ? null : _enviar,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            child: _enviando
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.marfil))
                : const Text('SOLICITAR CITA', style: TextStyle(letterSpacing: 1.6)),
          ),
        ],
      ),
    );
  }
}

// =====================================================================
// MI CITA (cliente)
// =====================================================================

/// Detalle de una cita para el cliente, con la opción de cancelarla.
/// Devuelve true si la canceló.
Future<bool?> mostrarCitaCliente(BuildContext context, Cita cita) => _hoja<bool>(
      context,
      (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _asa(),
            Row(
              children: [
                Expanded(child: Text(cita.tipo.etiqueta, style: AppTextos.titulo)),
                ChipEstadoCita(estado: cita.estado),
              ],
            ),
            const SizedBox(height: 6),
            Text('${fechaLarga(cita.inicio)} · ${textoHora(cita.inicio)}'.toUpperCase(), style: AppTextos.etiquetaSuave),
            const SizedBox(height: 14),
            Row(children: [
              const Icon(Icons.storefront_outlined, color: AppColors.musgo, size: 20),
              const SizedBox(width: 8),
              Text(cita.tallerNombre ?? 'Taller', style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
            if (cita.estado == EstadoCita.solicitada) ...[
              const SizedBox(height: 10),
              const Text('El taller aún no confirma. Te llegará una notificación cuando lo haga.',
                  style: TextStyle(color: AppColors.textGrey)),
            ],
            if ((cita.notas ?? '').isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(cita.notas!, style: const TextStyle(height: 1.4)),
            ],
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: () async {
                final navigator = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(ctx);
                try {
                  await CitasService().cambiarEstado(cita.id, EstadoCita.cancelada);
                  messenger.showSnackBar(const SnackBar(content: Text('Cita cancelada. El taller ya lo sabe.')));
                  navigator.pop(true);
                } catch (e) {
                  messenger.showSnackBar(SnackBar(content: Text(mensajeDeError(e)), backgroundColor: AppColors.error));
                }
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                side: const BorderSide(color: AppColors.danger),
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('CANCELAR CITA'),
            ),
          ],
        ),
      ),
    );
