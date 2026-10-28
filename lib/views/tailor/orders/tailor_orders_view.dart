import 'package:flutter/material.dart';
import '../../../controllers/tailor_orders_controller.dart';
import '../../../core/app_colors.dart';
import '../../../core/formatos.dart';
import '../../../models/pedido.dart';
import '../../../models/usuario.dart';
import '../../../shared/widgets/estado_pedido_chip.dart';
import 'nuevo_pedido_sheet.dart';
import 'pedido_detalle_view.dart';

/// Pestaña Pedidos: todos los pedidos del taller con búsqueda y filtro
/// por estado. El resumen del día está en Inicio.
class TailorOrdersView extends StatefulWidget {
  final String tallerId;
  final AppRole rol;

  /// Abre el chat con el cliente de un pedido.
  final void Function(String clienteId)? onEscribirCliente;

  /// Cambia cada vez que el usuario vuelve a esta pestaña, para recargar.
  final int recarga;

  /// Controlador externo: lo pasa TailorMainView (para que otras pestañas
  /// puedan abrir Pedidos con un filtro) o una prueba. Si es null, la
  /// vista crea el suyo.
  final TailorOrdersController? controller;

  const TailorOrdersView({
    super.key,
    required this.tallerId,
    required this.rol,
    this.onEscribirCliente,
    this.recarga = 0,
    this.controller,
  });

  @override
  State<TailorOrdersView> createState() => _TailorOrdersViewState();
}

class _TailorOrdersViewState extends State<TailorOrdersView> {
  late final TailorOrdersController _controller;

  @override
  void initState() {
    super.initState();
    _controller =
        widget.controller ?? TailorOrdersController(tallerId: widget.tallerId);
    _controller.cargar();
  }

  @override
  void didUpdateWidget(TailorOrdersView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.recarga != oldWidget.recarga) _controller.cargar();
  }

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  Future<void> _nuevoPedido() async {
    final creado = await mostrarNuevoPedido(context, widget.tallerId);
    if (creado != null) _controller.actualizarLocal(creado);
  }

  void _abrirDetalle(Pedido pedido) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PedidoDetalleView(
          pedido: pedido,
          rol: widget.rol,
          onCambio: _controller.actualizarLocal,
          onEliminado: _controller.quitarLocal,
          onEscribirCliente: widget.onEscribirCliente,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _nuevoPedido,
        backgroundColor: AppColors.verde,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Nuevo pedido',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => Column(
            children: [
              _Cabecera(controller: _controller),
              Expanded(child: _buildLista()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLista() {
    if (_controller.cargando && _controller.pedidos.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.verde),
      );
    }
    if (_controller.errorCarga != null && _controller.pedidos.isEmpty) {
      return _Vacio(
        icono: Icons.cloud_off,
        titulo: 'No se pudieron cargar los pedidos',
        texto: _controller.errorCarga!,
        accion: 'Reintentar',
        onAccion: _controller.cargar,
      );
    }

    final visibles = _controller.visibles;
    return RefreshIndicator(
      onRefresh: _controller.cargar,
      color: AppColors.verde,
      child: visibles.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [_buildVacio()],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemCount: visibles.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) => _Centrado(
                child: _PedidoCard(
                  pedido: visibles[i],
                  hoy: _controller.ahora,
                  onTap: () => _abrirDetalle(visibles[i]),
                ),
              ),
            ),
    );
  }

  Widget _buildVacio() {
    if (_controller.pedidos.isEmpty) {
      return _Vacio(
        icono: Icons.assignment_outlined,
        titulo: 'Aún no hay pedidos',
        texto: 'Registra el primer encargo de un cliente.',
        accion: 'Crear pedido',
        onAccion: _nuevoPedido,
      );
    }
    if (_controller.busqueda.trim().isNotEmpty) {
      return _Vacio(
        icono: Icons.search_off,
        titulo: 'Sin resultados',
        texto: 'Ningún pedido coincide con "${_controller.busqueda.trim()}".',
      );
    }
    return _Vacio(
      icono: Icons.inbox_outlined,
      titulo: 'Nada por aquí',
      texto: _controller.soloActivos
          ? 'No hay pedidos activos.'
          : 'No hay pedidos en estado "${_controller.filtro!.valor}".',
    );
  }
}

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

class _Cabecera extends StatelessWidget {
  final TailorOrdersController controller;

  const _Cabecera({required this.controller});

  @override
  Widget build(BuildContext context) {
    final activos = controller.pedidos.where((p) => p.activo).length;

    return _Centrado(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pedidos',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: AppColors.textoOscuro,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              activos == 1 ? '1 pedido activo' : '$activos pedidos activos',
              style: const TextStyle(fontSize: 14, color: AppColors.textoGris),
            ),
            const SizedBox(height: 16),
            TextField(
              onChanged: controller.buscar,
              decoration: InputDecoration(
                hintText: 'Buscar por cliente, prenda o nota',
                hintStyle: const TextStyle(color: AppColors.textoGris),
                prefixIcon: const Icon(Icons.search, color: AppColors.textoGris),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.borde),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.verde),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _Filtro(
                    etiqueta: 'Todos',
                    cantidad: controller.contar(null),
                    seleccionado:
                        controller.filtro == null && !controller.soloActivos,
                    onTap: () => controller.cambiarFiltro(null),
                  ),
                  _Filtro(
                    etiqueta: 'Activos',
                    cantidad: controller.contarActivos,
                    seleccionado: controller.soloActivos,
                    onTap: controller.verActivos,
                  ),
                  for (final estado in EstadoPedido.values)
                    _Filtro(
                      etiqueta: estado.valor,
                      cantidad: controller.contar(estado),
                      seleccionado: controller.filtro == estado,
                      onTap: () => controller.cambiarFiltro(estado),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Filtro extends StatelessWidget {
  final String etiqueta;
  final int cantidad;
  final bool seleccionado;
  final VoidCallback onTap;

  const _Filtro({
    required this.etiqueta,
    required this.cantidad,
    required this.seleccionado,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorTexto = seleccionado ? Colors.white : AppColors.textoOscuro;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: seleccionado ? AppColors.verde : Colors.white,
        shape: StadiumBorder(
          side: BorderSide(
            color: seleccionado ? AppColors.verde : AppColors.borde,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  etiqueta,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colorTexto,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(
                    color: seleccionado
                        ? Colors.white.withValues(alpha: 0.2)
                        : AppColors.fondo,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$cantidad',
                    style: TextStyle(fontSize: 12, color: colorTexto),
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

class _PedidoCard extends StatelessWidget {
  final Pedido pedido;
  final DateTime hoy;
  final VoidCallback onTap;

  const _PedidoCard({
    required this.pedido,
    required this.hoy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final nombre = pedido.clienteNombre ?? 'Cliente sin nombre';
    final iniciales = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borde),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: AppColors.verdeSuave,
                    child: Text(
                      iniciales,
                      style: const TextStyle(
                        color: AppColors.verde,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textoOscuro,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          pedido.prendaNombre ??
                              pedido.observaciones ??
                              'Pedido personalizado',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textoGris,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (pedido.precioTotal > 0)
                    Text(
                      moneda(pedido.precioTotal),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textoOscuro,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  EstadoPedidoChip(estado: pedido.estado),
                  const Spacer(),
                  _FechaEntrega(pedido: pedido, hoy: hoy),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FechaEntrega extends StatelessWidget {
  final Pedido pedido;
  final DateTime hoy;

  const _FechaEntrega({required this.pedido, required this.hoy});

  @override
  Widget build(BuildContext context) {
    final fecha = pedido.fechaEntrega;
    if (fecha == null) {
      return const Text(
        'Sin fecha',
        style: TextStyle(fontSize: 12, color: AppColors.textoGris),
      );
    }

    // Entregado: solo la fecha, sin urgencia
    if (!pedido.activo) {
      return Text(
        fechaCorta(fecha),
        style: const TextStyle(fontSize: 12, color: AppColors.textoGris),
      );
    }

    final dias = pedido.diasParaEntrega(hoy)!;
    final colores = ColoresEntrega.desde(dias);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: colores.fondo,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.event_outlined, size: 14, color: colores.color),
          const SizedBox(width: 4),
          Text(
            '${fechaCorta(fecha)} · ${textoEntrega(dias)}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colores.color,
            ),
          ),
        ],
      ),
    );
  }
}

class _Vacio extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String texto;
  final String? accion;
  final VoidCallback? onAccion;

  const _Vacio({
    required this.icono,
    required this.titulo,
    required this.texto,
    this.accion,
    this.onAccion,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 64, 32, 32),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: AppColors.verdeSuave,
              shape: BoxShape.circle,
            ),
            child: Icon(icono, color: AppColors.verde, size: 30),
          ),
          const SizedBox(height: 16),
          Text(
            titulo,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textoOscuro,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textoGris, height: 1.4),
          ),
          if (accion != null) ...[
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onAccion,
              style: FilledButton.styleFrom(backgroundColor: AppColors.verde),
              child: Text(accion!),
            ),
          ],
        ],
      ),
    );
  }
}
