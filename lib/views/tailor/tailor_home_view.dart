import 'package:flutter/material.dart';
import '../../controllers/tailor_home_controller.dart';
import '../../core/formatos.dart';
import '../../models/pedido.dart';
import 'widgets/create_order_bottom_sheet.dart';

const _verde = Color(0xFF1A4331);
const _verdeClaro = Color(0xFF2D6A4F);
const _verdeSuave = Color(0xFFE8F1EC);
const _fondo = Color(0xFFF8FAFC);
const _textoOscuro = Color(0xFF0F172A);
const _textoGris = Color(0xFF64748B);

/// Pantalla de Inicio del sastre: saludo, resumen del taller, accesos
/// rápidos y próximas entregas.
class TailorHomeView extends StatefulWidget {
  final String tallerId;
  final VoidCallback onVerPedidos;
  final VoidCallback onVerClientes;

  /// Cambia cada vez que el usuario vuelve a esta pestaña, para recargar.
  final int recarga;

  /// Solo para pruebas y vistas previas; normalmente se crea uno propio.
  final TailorHomeController? controller;

  const TailorHomeView({
    super.key,
    required this.tallerId,
    required this.onVerPedidos,
    required this.onVerClientes,
    this.recarga = 0,
    this.controller,
  });

  @override
  State<TailorHomeView> createState() => _TailorHomeViewState();
}

class _TailorHomeViewState extends State<TailorHomeView> {
  late final TailorHomeController _controller;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ??
        TailorHomeController(tallerId: widget.tallerId);
    _controller.cargar();
  }

  @override
  void didUpdateWidget(TailorHomeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.recarga != oldWidget.recarga) _controller.cargar();
  }

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  void _nuevoPedido() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CreateOrderBottomSheet(
        tallerId: widget.tallerId,
        onOrderCreated: _controller.cargar,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _fondo,
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          if (_controller.cargando && _controller.taller == null) {
            return const Center(child: CircularProgressIndicator(color: _verde));
          }
          if (_controller.taller == null) {
            return _Error(
              mensaje: _controller.errorCarga ?? 'No se pudo cargar el inicio.',
              onReintentar: _controller.cargar,
            );
          }
          return RefreshIndicator(
            onRefresh: _controller.cargar,
            color: _verde,
            child: ListView(
              padding: EdgeInsets.zero,
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                _Encabezado(controller: _controller),
                _Centrado(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                    child: _buildContenido(),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildContenido() {
    final entregas = _controller.proximasEntregas;
    final sinPedidos = _controller.pedidos.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _AccionRapida(
                icono: Icons.add_rounded,
                titulo: 'Nuevo pedido',
                subtitulo: 'Registrar un encargo',
                destacada: true,
                onTap: _nuevoPedido,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _AccionRapida(
                icono: Icons.people_alt_outlined,
                titulo: 'Clientes',
                subtitulo: 'Ver y agregar',
                onTap: widget.onVerClientes,
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Próximas entregas',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _textoOscuro,
                ),
              ),
            ),
            if (!sinPedidos)
              TextButton(
                onPressed: widget.onVerPedidos,
                style: TextButton.styleFrom(foregroundColor: _verde),
                child: const Text(
                  'Ver pedidos',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (sinPedidos)
          _SinPedidos(onCrear: _nuevoPedido)
        else if (entregas.isEmpty)
          const _Aviso(
            icono: Icons.event_available_outlined,
            texto: 'Todo al día: no hay entregas pendientes.',
          )
        else
          for (final pedido in entregas) ...[
            _EntregaTile(pedido: pedido, hoy: _controller.ahora),
            const SizedBox(height: 10),
          ],
        if (_controller.activosSinFecha > 0) ...[
          const SizedBox(height: 6),
          Text(
            _controller.activosSinFecha == 1
                ? '1 pedido activo no tiene fecha de entrega.'
                : '${_controller.activosSinFecha} pedidos activos no tienen fecha de entrega.',
            style: const TextStyle(fontSize: 13, color: _textoGris),
          ),
        ],
      ],
    );
  }
}

/// Limita el ancho del contenido en pantallas grandes (web, tablet).
class _Centrado extends StatelessWidget {
  final Widget child;

  const _Centrado({required this.child});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: child,
      ),
    );
  }
}

class _Encabezado extends StatelessWidget {
  final TailorHomeController controller;

  const _Encabezado({required this.controller});

  @override
  Widget build(BuildContext context) {
    final ahora = controller.ahora;
    final nombre = controller.nombreUsuario;
    final textoSaludo =
        nombre == null ? saludo(ahora) : '${saludo(ahora)}, $nombre';

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [_verde, _verdeClaro],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: SafeArea(
        bottom: false,
        child: _Centrado(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fechaLarga(ahora),
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.white.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  textoSaludo,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.storefront_outlined,
                      size: 16,
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        controller.taller!.name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        _Metrica(
                          valor: controller.contar(EstadoPedido.pendiente),
                          etiqueta: 'Pendientes',
                        ),
                        const _Separador(),
                        _Metrica(
                          valor: controller.contar(EstadoPedido.enProceso),
                          etiqueta: 'En proceso',
                        ),
                        const _Separador(),
                        _Metrica(
                          valor: controller.contar(EstadoPedido.terminado),
                          etiqueta: 'Listos',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Metrica extends StatelessWidget {
  final int valor;
  final String etiqueta;

  const _Metrica({required this.valor, required this.etiqueta});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            '$valor',
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            etiqueta,
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.75),
            ),
          ),
        ],
      ),
    );
  }
}

class _Separador extends StatelessWidget {
  const _Separador();

  @override
  Widget build(BuildContext context) {
    return VerticalDivider(
      width: 1,
      thickness: 1,
      indent: 4,
      endIndent: 4,
      color: Colors.white.withValues(alpha: 0.2),
    );
  }
}

class _AccionRapida extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String subtitulo;
  final bool destacada;
  final VoidCallback onTap;

  const _AccionRapida({
    required this.icono,
    required this.titulo,
    required this.subtitulo,
    required this.onTap,
    this.destacada = false,
  });

  @override
  Widget build(BuildContext context) {
    final fondoIcono = destacada ? _verde : _verdeSuave;
    final colorIcono = destacada ? Colors.white : _verde;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: fondoIcono,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icono, color: colorIcono, size: 22),
              ),
              const SizedBox(height: 12),
              Text(
                titulo,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: _textoOscuro,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitulo,
                style: const TextStyle(fontSize: 12, color: _textoGris),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EntregaTile extends StatelessWidget {
  final Pedido pedido;
  final DateTime hoy;

  const _EntregaTile({required this.pedido, required this.hoy});

  @override
  Widget build(BuildContext context) {
    final dias = pedido.diasParaEntrega(hoy)!;
    final urgencia = _Urgencia.desde(dias);
    final fecha = pedido.fechaEntrega!;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: urgencia.fondo,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Text(
                  '${fecha.day}',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: urgencia.color,
                    height: 1.1,
                  ),
                ),
                Text(
                  fechaCorta(fecha).split(' ').last,
                  style: TextStyle(fontSize: 12, color: urgencia.color),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pedido.clienteNombre ?? 'Cliente sin nombre',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _textoOscuro,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  pedido.prendaNombre ?? 'Prenda / servicio',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: _textoGris),
                ),
                const SizedBox(height: 6),
                _EstadoChip(estado: pedido.estado),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            textoEntrega(dias),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: urgencia.color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Colores según lo cerca que está la entrega.
class _Urgencia {
  final Color color;
  final Color fondo;

  const _Urgencia(this.color, this.fondo);

  factory _Urgencia.desde(int dias) {
    if (dias < 0) return const _Urgencia(Color(0xFFB91C1C), Color(0xFFFEE2E2));
    if (dias <= 1) return const _Urgencia(Color(0xFFB45309), Color(0xFFFEF3C7));
    return const _Urgencia(_verde, _verdeSuave);
  }
}

class _EstadoChip extends StatelessWidget {
  final EstadoPedido estado;

  const _EstadoChip({required this.estado});

  @override
  Widget build(BuildContext context) {
    final color = switch (estado) {
      EstadoPedido.pendiente => const Color(0xFFD97706),
      EstadoPedido.enProceso => const Color(0xFF2563EB),
      EstadoPedido.terminado => const Color(0xFF059669),
      EstadoPedido.entregado => _textoGris,
    };

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          estado.valor,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _SinPedidos extends StatelessWidget {
  final VoidCallback onCrear;

  const _SinPedidos({required this.onCrear});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: _verdeSuave,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.checkroom_outlined, color: _verde, size: 32),
          ),
          const SizedBox(height: 16),
          const Text(
            'Aún no tienes pedidos',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: _textoOscuro,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Cuando registres un encargo, sus fechas de entrega aparecerán aquí.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: _textoGris, height: 1.4),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: onCrear,
            style: FilledButton.styleFrom(
              backgroundColor: _verde,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text('Crear primer pedido'),
          ),
        ],
      ),
    );
  }
}

class _Aviso extends StatelessWidget {
  final IconData icono;
  final String texto;

  const _Aviso({required this.icono, required this.texto});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _verdeSuave,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icono, color: _verde),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(fontSize: 14, color: _verde),
            ),
          ),
        ],
      ),
    );
  }
}

class _Error extends StatelessWidget {
  final String mensaje;
  final VoidCallback onReintentar;

  const _Error({required this.mensaje, required this.onReintentar});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off, size: 56, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700, fontSize: 15),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onReintentar,
              icon: const Icon(Icons.refresh, color: _verde),
              label: const Text('Reintentar', style: TextStyle(color: _verde)),
            ),
          ],
        ),
      ),
    );
  }
}
