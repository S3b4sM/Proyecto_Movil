import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import '../../core/app_error.dart';
import '../../core/formatos.dart';
import '../../models/resena.dart';
import '../../services/resenas_service.dart';

const _ambar = Color(0xFFF5A623);

/// Estrellas de solo lectura (admite medias estrellas: 4,5).
class Estrellas extends StatelessWidget {
  final double valor;
  final double tamano;

  const Estrellas({super.key, required this.valor, this.tamano = 16});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            valor >= i
                ? Icons.star_rounded
                : valor >= i - 0.5
                    ? Icons.star_half_rounded
                    : Icons.star_outline_rounded,
            size: tamano,
            color: valor >= i - 0.5 ? _ambar : AppColors.borde,
          ),
      ],
    );
  }
}

/// "★ 4,6 (12)"; "Nuevo" si aún no tiene calificaciones.
class InsigniaCalificacion extends StatelessWidget {
  final ResumenCalificacion resumen;
  final double tamano;

  const InsigniaCalificacion({super.key, required this.resumen, this.tamano = 12.5});

  @override
  Widget build(BuildContext context) {
    final vacia = resumen.vacia;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: vacia ? AppColors.mutedBg : const Color(0xFFFFF4DE),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(vacia ? Icons.auto_awesome_rounded : Icons.star_rounded,
              size: tamano + 2, color: vacia ? AppColors.textoGris : _ambar),
          const SizedBox(width: 3),
          Text(
            vacia ? 'Nuevo' : '${resumen.texto} (${resumen.total})',
            style: TextStyle(
              fontSize: tamano,
              fontWeight: FontWeight.bold,
              color: vacia ? AppColors.textoGris : const Color(0xFF8A5A00),
            ),
          ),
        ],
      ),
    );
  }
}

/// Hoja para calificar un pedido entregado. [alTaller] es true cuando el
/// cliente califica al taller. Devuelve la reseña guardada.
Future<Resena?> mostrarCalificar(
  BuildContext context, {
  required String pedidoId,
  required bool alTaller,
  required String nombre,
  Resena? actual,
}) {
  return showModalBottomSheet<Resena>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => _HojaCalificar(pedidoId: pedidoId, alTaller: alTaller, nombre: nombre, actual: actual),
  );
}

class _HojaCalificar extends StatefulWidget {
  final String pedidoId;
  final bool alTaller;
  final String nombre;
  final Resena? actual;

  const _HojaCalificar({required this.pedidoId, required this.alTaller, required this.nombre, this.actual});

  @override
  State<_HojaCalificar> createState() => _HojaCalificarState();
}

class _HojaCalificarState extends State<_HojaCalificar> {
  late int _estrellas = widget.actual?.calificacion ?? 0;
  late final Set<String> _etiquetas = {...?widget.actual?.etiquetas};
  late final _comentario = TextEditingController(text: widget.actual?.comentario ?? '');
  bool _guardando = false;

  static const _textos = ['', 'Muy malo', 'Malo', 'Regular', 'Bueno', '¡Excelente!'];

  @override
  void dispose() {
    _comentario.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_estrellas == 0 || _guardando) return;
    setState(() => _guardando = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final resena = await ResenasService().calificarPedido(
        pedidoId: widget.pedidoId,
        calificacion: _estrellas,
        comentario: _comentario.text,
        etiquetas: _etiquetas.toList(),
      );
      messenger.showSnackBar(const SnackBar(
        content: Text('¡Gracias por tu calificación!'),
        backgroundColor: AppColors.verde,
      ));
      navigator.pop(resena);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(mensajeDeError(e)), backgroundColor: AppColors.error));
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final opciones = widget.alTaller ? Resena.etiquetasParaTaller : Resena.etiquetasParaCliente;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: AppColors.borde, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              widget.alTaller ? '¿Cómo te fue con ${widget.nombre}?' : '¿Cómo fue trabajar con ${widget.nombre}?',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Cormorant',
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textoOscuro,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.alTaller
                  ? 'Tu opinión ayuda a otros clientes a elegir taller.'
                  : 'Solo la ven tu taller y el cliente, después de que él califique.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppColors.textoGris),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    tooltip: '$i ${i == 1 ? 'estrella' : 'estrellas'}',
                    onPressed: () => setState(() => _estrellas = i),
                    iconSize: 42,
                    padding: EdgeInsets.zero,
                    icon: AnimatedScale(
                      scale: i == _estrellas ? 1.18 : 1,
                      duration: const Duration(milliseconds: 160),
                      child: Icon(
                        i <= _estrellas ? Icons.star_rounded : Icons.star_outline_rounded,
                        color: i <= _estrellas ? _ambar : AppColors.borde,
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(
              height: 22,
              child: Text(
                _textos[_estrellas],
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.goldDark),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final e in opciones)
                  FilterChip(
                    label: Text(e),
                    selected: _etiquetas.contains(e),
                    selectedColor: AppColors.verdeSuave,
                    checkmarkColor: AppColors.verde,
                    onSelected: (v) => setState(() => v ? _etiquetas.add(e) : _etiquetas.remove(e)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _comentario,
              maxLines: 3,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: widget.alTaller ? 'Cuéntanos tu experiencia (opcional)' : 'Comentario (opcional)',
                filled: true,
                fillColor: AppColors.fondo,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _estrellas == 0 || _guardando ? null : _guardar,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.verde,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: _guardando
                  ? const SizedBox(
                      width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Text(
                      _estrellas == 0 ? 'Elige las estrellas' : (widget.actual == null ? 'Enviar calificación' : 'Guardar cambios'),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Una reseña: quién, estrellas, fecha, etiquetas y comentario.
class TarjetaResena extends StatelessWidget {
  final Resena resena;

  /// Texto encima del nombre, p. ej. "Tu calificación".
  final String? titulo;

  const TarjetaResena({super.key, required this.resena, this.titulo});

  @override
  Widget build(BuildContext context) {
    final nombre = resena.autorNombre.trim().isEmpty ? 'Anónimo' : resena.autorNombre.trim();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (titulo != null) ...[
            Text(titulo!,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.goldDark)),
            const SizedBox(height: 6),
          ],
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.verdeSuave,
                child: Text(
                  nombre[0].toUpperCase(),
                  style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.verde),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(nombre, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textoOscuro)),
                    Estrellas(valor: resena.calificacion.toDouble(), tamano: 15),
                  ],
                ),
              ),
              Text(fechaCorta(resena.fecha), style: const TextStyle(fontSize: 11.5, color: AppColors.textoGris)),
            ],
          ),
          if (resena.etiquetas.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in resena.etiquetas)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: AppColors.verdeSuave, borderRadius: BorderRadius.circular(8)),
                    child: Text(e, style: const TextStyle(fontSize: 11.5, color: AppColors.verde)),
                  ),
              ],
            ),
          ],
          if ((resena.comentario ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(resena.comentario!.trim(), style: const TextStyle(color: AppColors.textoOscuro, height: 1.4)),
          ],
        ],
      ),
    );
  }
}

/// Calificaciones de un pedido entregado, vistas desde un lado: la mía
/// (con botón para calificar o editar) y la que me dejó el otro lado.
class ResenasDelPedido extends StatefulWidget {
  final String pedidoId;

  /// Quien mira es del taller (califica al cliente) o es el cliente.
  final bool soyTaller;

  /// Nombre del otro lado: el cliente o el taller.
  final String nombreOtro;

  /// Abre la hoja de calificar apenas carga si aún no ha calificado.
  final bool pedirAlCargar;

  /// Se llama después de calificar o editar.
  final VoidCallback? onCambio;

  const ResenasDelPedido({
    super.key,
    required this.pedidoId,
    required this.soyTaller,
    required this.nombreOtro,
    this.pedirAlCargar = false,
    this.onCambio,
  });

  @override
  State<ResenasDelPedido> createState() => _ResenasDelPedidoState();
}

class _ResenasDelPedidoState extends State<ResenasDelPedido> {
  List<Resena> _resenas = [];
  bool _cargando = true;
  String? _error;

  AutorResena get _miLado => widget.soyTaller ? AutorResena.taller : AutorResena.cliente;
  Resena? get _mia => _resenas.where((r) => r.autor == _miLado).firstOrNull;
  Resena? get _delOtro => _resenas.where((r) => r.autor != _miLado).firstOrNull;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final lista = await ResenasService().deUnPedido(widget.pedidoId);
      if (!mounted) return;
      setState(() {
        _resenas = lista;
        _cargando = false;
        _error = null;
      });
      if (widget.pedirAlCargar && _mia == null) _calificar();
    } catch (e) {
      if (mounted) {
        setState(() {
          _cargando = false;
          _error = mensajeDeError(e);
        });
      }
    }
  }

  Future<void> _calificar() async {
    final nueva = await mostrarCalificar(
      context,
      pedidoId: widget.pedidoId,
      alTaller: !widget.soyTaller,
      nombre: widget.nombreOtro,
      actual: _mia,
    );
    // Al calificar, el cliente ya puede ver lo que le dejó el taller
    if (nueva == null) return;
    widget.onCambio?.call();
    _cargar();
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    if (_error != null) {
      return Text(_error!, style: const TextStyle(color: AppColors.textoGris, fontSize: 12.5));
    }
    final mia = _mia;
    final delOtro = _delOtro;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (mia == null)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8EA),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                const Icon(Icons.star_rounded, color: _ambar, size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.soyTaller ? 'Califica a ${widget.nombreOtro}' : '¿Qué tal te fue con ${widget.nombreOtro}?',
                    style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textoOscuro),
                  ),
                ),
                FilledButton(
                  onPressed: _calificar,
                  style: FilledButton.styleFrom(backgroundColor: AppColors.verde),
                  child: const Text('Calificar'),
                ),
              ],
            ),
          )
        else
          Stack(
            children: [
              TarjetaResena(resena: mia, titulo: 'TU CALIFICACIÓN'),
              Positioned(
                top: 4,
                right: 4,
                child: IconButton(
                  tooltip: 'Editar calificación',
                  icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.textoGris),
                  onPressed: _calificar,
                ),
              ),
            ],
          ),
        const SizedBox(height: 10),
        if (delOtro != null)
          TarjetaResena(
            resena: delOtro,
            titulo: widget.soyTaller ? 'LO QUE OPINÓ EL CLIENTE' : 'LO QUE OPINÓ EL TALLER',
          )
        else
          Text(
            widget.soyTaller
                ? '${widget.nombreOtro} aún no ha calificado este pedido.'
                : mia == null
                    ? 'Cuando califiques, podrás ver lo que opinó el taller de ti.'
                    : 'El taller aún no te ha calificado.',
            style: const TextStyle(fontSize: 12.5, color: AppColors.textoGris),
          ),
      ],
    );
  }
}

/// "Lo que dicen los clientes" de un taller: promedio, barras por
/// estrellas y las reseñas más recientes. Se carga sola.
class SeccionResenasTaller extends StatefulWidget {
  final String tallerId;
  final String titulo;

  const SeccionResenasTaller({super.key, required this.tallerId, this.titulo = 'Lo que dicen los clientes'});

  @override
  State<SeccionResenasTaller> createState() => _SeccionResenasTallerState();
}

class _SeccionResenasTallerState extends State<SeccionResenasTaller> {
  late Future<(ResumenCalificacion, List<Resena>)> _datos = _cargar();
  bool _todas = false;

  Future<(ResumenCalificacion, List<Resena>)> _cargar() async {
    final servicio = ResenasService();
    final resultados = await Future.wait([
      servicio.resumenTalleres([widget.tallerId]),
      servicio.deTaller(widget.tallerId, limite: 30),
    ]);
    final resumen = (resultados[0] as Map<String, ResumenCalificacion>)[widget.tallerId] ?? ResumenCalificacion.vacio;
    return (resumen, resultados[1] as List<Resena>);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(ResumenCalificacion, List<Resena>)>(
      future: _datos,
      builder: (context, snapshot) {
        final titulo = Text(
          widget.titulo,
          style: const TextStyle(
            fontFamily: 'Cormorant',
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.textoOscuro,
          ),
        );
        if (snapshot.connectionState != ConnectionState.done) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            titulo,
            const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
          ]);
        }
        if (snapshot.hasError) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            titulo,
            const SizedBox(height: 8),
            Text(mensajeDeError(snapshot.error!), style: const TextStyle(color: AppColors.textoGris)),
            TextButton(onPressed: () => setState(() => _datos = _cargar()), child: const Text('Reintentar')),
          ]);
        }
        final (resumen, resenas) = snapshot.data!;
        final visibles = _todas ? resenas : resenas.take(3).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            titulo,
            const SizedBox(height: 12),
            if (resumen.vacia)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borde),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.auto_awesome_rounded, color: AppColors.gold),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Aún no tiene reseñas. Las calificaciones aparecen cuando los clientes reciben sus pedidos.',
                        style: TextStyle(color: AppColors.textoGris),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              _ResumenConBarras(resumen: resumen),
              const SizedBox(height: 12),
              for (final r in visibles) ...[
                TarjetaResena(resena: r),
                const SizedBox(height: 8),
              ],
              if (resenas.length > 3)
                TextButton(
                  onPressed: () => setState(() => _todas = !_todas),
                  style: TextButton.styleFrom(foregroundColor: AppColors.verde),
                  child: Text(_todas ? 'Ver menos' : 'Ver las ${resenas.length} reseñas'),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _ResumenConBarras extends StatelessWidget {
  final ResumenCalificacion resumen;

  const _ResumenConBarras({required this.resumen});

  @override
  Widget build(BuildContext context) {
    final maximo = resumen.porEstrellas.isEmpty ? 1 : resumen.porEstrellas.reduce((a, b) => a > b ? a : b);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borde),
      ),
      child: Row(
        children: [
          Column(
            children: [
              Text(
                resumen.texto,
                style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w800, color: AppColors.textoOscuro),
              ),
              Estrellas(valor: resumen.promedio, tamano: 16),
              const SizedBox(height: 2),
              Text(
                '${resumen.total} ${resumen.total == 1 ? 'reseña' : 'reseñas'}',
                style: const TextStyle(fontSize: 12, color: AppColors.textoGris),
              ),
            ],
          ),
          const SizedBox(width: 18),
          if (resumen.porEstrellas.length == 5)
            Expanded(
              child: Column(
                children: [
                  for (var e = 5; e >= 1; e--)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 14,
                            child: Text('$e', style: const TextStyle(fontSize: 12, color: AppColors.textoGris)),
                          ),
                          const Icon(Icons.star_rounded, size: 12, color: _ambar),
                          const SizedBox(width: 6),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: maximo == 0 ? 0 : resumen.porEstrellas[e - 1] / maximo,
                                minHeight: 7,
                                color: _ambar,
                                backgroundColor: AppColors.mutedBg,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
