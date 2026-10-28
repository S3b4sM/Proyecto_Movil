import 'package:flutter/material.dart';
import '../../../controllers/tailor_clientes_controller.dart';
import '../../../core/app_colors.dart';
import '../../../models/cliente.dart';
import '../../../models/usuario.dart';
import 'cliente_detalle_view.dart';
import 'cliente_form_sheet.dart';

/// Pestaña Clientes del taller: búsqueda, filtro por medidas y acceso a
/// la ficha de cada cliente.
class TailorClientsView extends StatefulWidget {
  final String tallerId;
  final AppRole rol;
  final void Function(String clienteId)? onEscribirCliente;

  /// Cambia cada vez que el usuario vuelve a esta pestaña, para recargar.
  final int recarga;

  /// Solo para pruebas y vistas previas.
  final TailorClientesController? controller;

  const TailorClientsView({
    super.key,
    required this.tallerId,
    required this.rol,
    this.onEscribirCliente,
    this.recarga = 0,
    this.controller,
  });

  @override
  State<TailorClientsView> createState() => _TailorClientsViewState();
}

class _TailorClientsViewState extends State<TailorClientsView> {
  late final TailorClientesController _controller;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ??
        TailorClientesController(tallerId: widget.tallerId, rol: widget.rol);
    _controller.cargar();
  }

  @override
  void didUpdateWidget(TailorClientsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.recarga != oldWidget.recarga) _controller.cargar();
  }

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  void _abrir(Cliente cliente) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ClienteDetalleView(
          cliente: cliente,
          clientesController: _controller,
          onEscribirCliente: widget.onEscribirCliente,
        ),
      ),
    );
  }

  Future<void> _nuevo() async {
    final creado = await mostrarClienteForm(context, _controller);
    if (creado != null && mounted) _abrir(creado);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _nuevo,
        backgroundColor: AppColors.verde,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Nuevo cliente',
            style: TextStyle(fontWeight: FontWeight.bold)),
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
    if (_controller.cargando && _controller.clientes.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: AppColors.verde));
    }
    if (_controller.errorCarga != null && _controller.clientes.isEmpty) {
      return _Vacio(
        icono: Icons.cloud_off,
        titulo: 'No se pudieron cargar los clientes',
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
              children: [
                if (_controller.clientes.isEmpty)
                  _Vacio(
                    icono: Icons.people_outline,
                    titulo: 'Aún no tienes clientes',
                    texto: 'Agrega a tus clientes para guardar sus medidas, '
                        'crear sus pedidos y chatear con ellos.',
                    accion: 'Agregar cliente',
                    onAccion: _nuevo,
                  )
                else
                  const _Vacio(
                    icono: Icons.search_off,
                    titulo: 'Sin resultados',
                    texto: 'Ningún cliente coincide con la búsqueda o el filtro.',
                  ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              itemCount: visibles.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) => Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: _ClienteCard(
                    cliente: visibles[i],
                    fichas: _controller.fichasDe(visibles[i]),
                    onTap: () => _abrir(visibles[i]),
                  ),
                ),
              ),
            ),
    );
  }
}

class _Cabecera extends StatelessWidget {
  final TailorClientesController controller;

  const _Cabecera({required this.controller});

  @override
  Widget build(BuildContext context) {
    final total = controller.clientes.length;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Clientes',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textoOscuro,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                total == 1 ? '1 cliente en el taller' : '$total clientes en el taller',
                style: const TextStyle(fontSize: 14, color: AppColors.textoGris),
              ),
              const SizedBox(height: 16),
              TextField(
                onChanged: controller.buscar,
                decoration: InputDecoration(
                  hintText: 'Buscar por nombre, correo o teléfono',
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
                    for (final (filtro, texto) in [
                      (FiltroClientes.todos, 'Todos'),
                      (FiltroClientes.conMedidas, 'Con medidas'),
                      (FiltroClientes.sinMedidas, 'Sin medidas'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text('$texto  ${controller.contar(filtro)}'),
                          selected: controller.filtro == filtro,
                          onSelected: (_) => controller.cambiarFiltro(filtro),
                          showCheckmark: false,
                          selectedColor: AppColors.verde,
                          backgroundColor: Colors.white,
                          side: BorderSide(
                            color: controller.filtro == filtro
                                ? AppColors.verde
                                : AppColors.borde,
                          ),
                          shape: const StadiumBorder(),
                          labelStyle: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: controller.filtro == filtro
                                ? Colors.white
                                : AppColors.textoOscuro,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClienteCard extends StatelessWidget {
  final Cliente cliente;
  final int fichas;
  final VoidCallback onTap;

  const _ClienteCard({
    required this.cliente,
    required this.fichas,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final contacto = cliente.telefono ?? cliente.email ?? 'Sin datos de contacto';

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
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.verdeSuave,
                    child: Text(
                      cliente.iniciales,
                      style: const TextStyle(
                        color: AppColors.verde,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (cliente.tieneCuenta)
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: AppColors.verde,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(Icons.phone_iphone,
                            size: 10, color: Colors.white),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cliente.nombreCompleto,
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
                      contacto,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: AppColors.textoGris),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _EtiquetaMedidas(fichas: fichas),
              const Icon(Icons.chevron_right, color: AppColors.textoGris),
            ],
          ),
        ),
      ),
    );
  }
}

class _EtiquetaMedidas extends StatelessWidget {
  final int fichas;

  const _EtiquetaMedidas({required this.fichas});

  @override
  Widget build(BuildContext context) {
    final tiene = fichas > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: tiene ? AppColors.verdeSuave : const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.straighten,
            size: 14,
            color: tiene ? AppColors.verde : const Color(0xFFB45309),
          ),
          const SizedBox(width: 4),
          Text(
            tiene ? '$fichas' : 'Sin medidas',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: tiene ? AppColors.verde : const Color(0xFFB45309),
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
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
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
            textAlign: TextAlign.center,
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
