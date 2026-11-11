import 'package:flutter/material.dart';
import '../../../controllers/medidas_controller.dart';
import '../../../core/app_colors.dart';
import '../../../core/app_tema.dart';
import '../../../core/formatos.dart';
import '../../../models/cita.dart';
import '../../../models/notificacion.dart';
import '../../../models/pedido.dart';
import '../../../services/citas_service.dart';
import '../../../services/inicio_cliente_service.dart';
import '../../../shared/widgets/campana_notificaciones.dart';
import '../../../shared/widgets/marca.dart';
import '../../../shared/widgets/resenas_widgets.dart';
import '../../medidas/fichas_medidas_view.dart';
import '../../tailor/agenda/cita_sheets.dart';
import '../taller/perfil_taller_view.dart';

/// Inicio del cliente, al estilo de una revista de moda: la marca arriba,
/// un saludo, la portada para explorar talleres, su próximo encargo,
/// accesos rápidos, talleres destacados y sus pedidos en curso.
class ClientHomeView extends StatefulWidget {
  /// Cambia de pestaña en ClientMainView (0 Inicio, 1 Mapa, 2 Pedidos,
  /// 3 Chat, 4 Perfil).
  final ValueChanged<int>? onNavigate;

  const ClientHomeView({super.key, this.onNavigate});

  @override
  State<ClientHomeView> createState() => _ClientHomeViewState();
}

class _ClientHomeViewState extends State<ClientHomeView> {
  static const _tabMapa = 1, _tabPedidos = 2, _tabChat = 3, _tabPerfil = 4;

  final _servicio = InicioClienteService();
  late Future<List<PedidoCliente>> _pedidos = _servicio.pedidosActivos();
  late Future<List<TallerDestacado>> _talleres = _servicio.talleresDestacados();
  late Future<List<Cita>> _citas = _cargarCitas();

  static const _consejos = [
    'Cuelga tus sacos en perchas anchas para conservar la forma de los hombros.',
    'Lava las camisas de lino en agua fría y plánchalas aún húmedas.',
    'Deja descansar tus trajes 24 horas entre usos para que la tela recupere su forma.',
    'Guarda las prendas de lana con bolsitas de cedro para protegerlas de las polillas.',
    'Tómate las medidas con ropa ligera y sin apretar la cinta.',
  ];

  void _navegar(int tab) => widget.onNavigate?.call(tab);

  Future<void> _refrescar() async {
    setState(() {
      _pedidos = _servicio.pedidosActivos();
      _talleres = _servicio.talleresDestacados();
      _citas = _cargarCitas();
    });
    await Future.wait([_pedidos, _talleres, _citas]);
  }

  /// Sin la migración de la agenda, simplemente no se muestran citas.
  Future<List<Cita>> _cargarCitas() => CitasService().misProximas().catchError((_) => <Cita>[]);

  /// Lleva a lo que avisa la notificación.
  void _abrirNotificacion(Notificacion n) {
    switch (n.tipo) {
      case 'mensaje':
        _navegar(_tabChat);
      case 'cita':
        setState(() => _citas = _cargarCitas());
      default:
        if (n.pedidoId != null) _navegar(_tabPedidos);
    }
  }

  Future<void> _abrirCita(Cita cita) async {
    final cancelada = await mostrarCitaCliente(context, cita);
    if (cancelada == true) setState(() => _citas = _cargarCitas());
  }

  void _misMedidas() {
    final controller = MedidasController.miCuenta();
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => FichasMedidasView(controller: controller)))
        .whenComplete(controller.dispose);
  }

  String _saludo() {
    final hora = DateTime.now().hour;
    if (hora < 12) return 'Buenos días';
    if (hora < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  @override
  Widget build(BuildContext context) {
    final nombre = _servicio.nombre;
    return Scaffold(
      appBar: BarraMarca(
        izquierda: IconButton(
          tooltip: 'Mi perfil',
          onPressed: () => _navegar(_tabPerfil),
          icon: const Icon(Icons.person_outline_rounded, color: AppColors.musgo),
        ),
        acciones: [
          // Pedidos, citas, mensajes y reseñas en tiempo real
          CampanaNotificaciones(onAbrir: _abrirNotificacion),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refrescar,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
          children: [
            Text(nombre.isEmpty ? '${_saludo()}.' : '${_saludo()}, $nombre.', style: AppTextos.titulo),
            const SizedBox(height: 4),
            const Text(
              '¿Qué prenda soñamos hoy?',
              style: TextStyle(fontSize: 14, color: AppColors.textGrey),
            ),
            const SizedBox(height: 20),
            _Portada(onExplorar: () => _navegar(_tabMapa)),
            const SizedBox(height: 26),
            FutureBuilder<List<PedidoCliente>>(
              future: _pedidos,
              builder: (context, snapshot) {
                final pedidos = snapshot.data ?? const [];
                if (pedidos.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 26),
                  child: _ProximoEncargo(pedido: pedidos.first, onTap: () => _navegar(_tabPedidos)),
                );
              },
            ),
            FutureBuilder<List<Cita>>(
              future: _citas,
              builder: (context, snapshot) {
                final citas = snapshot.data ?? const [];
                if (citas.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const TituloSeccion('Tus próximas citas'),
                      const SizedBox(height: 12),
                      for (final c in citas.take(3)) _FilaCita(cita: c, onTap: () => _abrirCita(c)),
                    ],
                  ),
                );
              },
            ),
            const TituloSeccion('Tu armario a medida'),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _Acceso(icono: Icons.straighten_rounded, texto: 'Mis medidas', onTap: _misMedidas),
                _Acceso(icono: Icons.receipt_long_outlined, texto: 'Pedidos', onTap: () => _navegar(_tabPedidos)),
                _Acceso(icono: Icons.chat_bubble_outline_rounded, texto: 'Mensajes', onTap: () => _navegar(_tabChat)),
                _Acceso(icono: Icons.storefront_outlined, texto: 'Talleres', onTap: () => _navegar(_tabMapa)),
              ],
            ),
            const SizedBox(height: 30),
            TituloSeccion('Talleres destacados', accion: 'Ver todos', onAccion: () => _navegar(_tabMapa)),
            const SizedBox(height: 14),
            SizedBox(
              height: 214,
              child: FutureBuilder<List<TallerDestacado>>(
                future: _talleres,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator(strokeWidth: 2));
                  }
                  final talleres = snapshot.data ?? const [];
                  if (talleres.isEmpty) {
                    return const Center(
                      child: Text('Pronto verás aquí los talleres de tu ciudad.',
                          style: TextStyle(color: AppColors.textGrey)),
                    );
                  }
                  return ListView.separated(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    itemCount: talleres.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 14),
                    itemBuilder: (context, i) => _TarjetaTaller(
                      taller: talleres[i],
                      onTap: () => abrirPerfilTaller(context, tallerId: talleres[i].id, nombre: talleres[i].nombre),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 30),
            TituloSeccion('Pedidos en curso', accion: 'Ver todos', onAccion: () => _navegar(_tabPedidos)),
            const SizedBox(height: 12),
            FutureBuilder<List<PedidoCliente>>(
              future: _pedidos,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                  );
                }
                final pedidos = snapshot.data ?? const [];
                if (pedidos.isEmpty) return _SinPedidos(onExplorar: () => _navegar(_tabMapa));
                return Column(
                  children: [
                    for (final p in pedidos.take(3))
                      _FilaPedido(pedido: p, onTap: () => _navegar(_tabPedidos)),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
            _Frase(consejo: _consejos[DateTime.now().day % _consejos.length]),
          ],
        ),
      ),
    );
  }
}

/// Portada tipo revista: título serif, etiqueta y botón, con el logo de
/// gran tamaño a la derecha.
class _Portada extends StatelessWidget {
  final VoidCallback onExplorar;

  const _Portada({required this.onExplorar});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.lino,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onExplorar,
        child: SizedBox(
          height: 196,
          child: Stack(
            children: [
              Positioned(
                right: -26,
                bottom: -18,
                child: Opacity(
                  opacity: 0.9,
                  child: Image.asset(LogoModistapp.verde, height: 190, filterQuality: FilterQuality.high),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TU PRENDA,\nA TU MEDIDA',
                      style: TextStyle(
                        fontFamily: AppFuentes.titulos,
                        fontSize: 25,
                        height: 1.05,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1,
                        color: AppColors.musgo,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('SASTRES Y MODISTAS CERCA DE TI', style: AppTextos.etiquetaSuave.copyWith(fontSize: 9.5)),
                    const Spacer(),
                    FilledButton(
                      onPressed: onExplorar,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        minimumSize: Size.zero,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      ),
                      child: const Text('EXPLORAR TALLERES', style: TextStyle(fontSize: 11, letterSpacing: 1.4)),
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

/// El encargo con la entrega más cercana, en verde musgo.
class _ProximoEncargo extends StatelessWidget {
  final PedidoCliente pedido;
  final VoidCallback onTap;

  const _ProximoEncargo({required this.pedido, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fecha = pedido.fechaEntrega;
    final dias = fecha == null ? null : DateTime(fecha.year, fecha.month, fecha.day).difference(primeraFechaEntrega(0)).inDays;
    return Material(
      color: AppColors.musgo,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('TU PRÓXIMO ENCARGO', style: AppTextos.etiquetaSuave.copyWith(color: AppColors.eucalipto)),
                  const Spacer(),
                  if (dias != null)
                    Text(
                      textoEntrega(dias).toUpperCase(),
                      style: AppTextos.etiquetaSuave.copyWith(color: AppColors.marfil),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                pedido.encargo,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextos.subtitulo.copyWith(color: AppColors.marfil, fontSize: 23),
              ),
              const SizedBox(height: 4),
              Text(pedido.taller, style: const TextStyle(color: AppColors.eucalipto, fontSize: 13)),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(pedido.estado.valor.toUpperCase(),
                      style: AppTextos.etiquetaSuave.copyWith(color: AppColors.marfil)),
                  const Spacer(),
                  Text('${(pedido.avance * 100).round()}%',
                      style: AppTextos.etiquetaSuave.copyWith(color: AppColors.marfil)),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: pedido.avance,
                  minHeight: 3,
                  color: AppColors.marfil,
                  backgroundColor: AppColors.marfil.withValues(alpha: 0.18),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Acceso en círculo con su nombre debajo (como las colecciones de MOYA).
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
        width: 74,
        child: Column(
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: const BoxDecoration(color: AppColors.lino, shape: BoxShape.circle),
              child: Icon(icono, color: AppColors.musgo, size: 24),
            ),
            const SizedBox(height: 8),
            Text(
              texto.toUpperCase(),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextos.etiquetaSuave.copyWith(fontSize: 9, color: AppColors.textDark, letterSpacing: 1),
            ),
          ],
        ),
      ),
    );
  }
}

/// Taller destacado: portada o logo, nombre y calificación.
class _TarjetaTaller extends StatelessWidget {
  final TallerDestacado taller;
  final VoidCallback onTap;

  const _TarjetaTaller({required this.taller, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final imagen = taller.portadaUrl ?? taller.logoUrl;
    return SizedBox(
      width: 152,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                height: 132,
                width: double.infinity,
                color: AppColors.lino,
                child: imagen == null
                    ? Padding(
                        padding: const EdgeInsets.all(30),
                        child: Image.asset(LogoModistapp.verde, opacity: const AlwaysStoppedAnimation(0.55)),
                      )
                    : Image.network(
                        imagen,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Icon(Icons.storefront_outlined, color: AppColors.salvia),
                      ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              taller.nombre.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextos.etiqueta.copyWith(fontSize: 11, letterSpacing: 1.2),
            ),
            const SizedBox(height: 3),
            Text(
              taller.especialidad ?? 'Sastrería',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
            ),
            const SizedBox(height: 5),
            InsigniaCalificacion(resumen: taller.calificacion, tamano: 11),
          ],
        ),
      ),
    );
  }
}

/// Pedido en curso en forma de fila de catálogo.
class _FilaPedido extends StatelessWidget {
  final PedidoCliente pedido;
  final VoidCallback onTap;

  const _FilaPedido({required this.pedido, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fecha = pedido.fechaEntrega;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.lino.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(color: AppColors.marfil, borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.checkroom_outlined, color: AppColors.musgo),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pedido.encargo.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextos.etiqueta.copyWith(fontSize: 11.5, letterSpacing: 1.1),
                      ),
                      const SizedBox(height: 3),
                      Text(pedido.taller,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey)),
                      const SizedBox(height: 6),
                      Text(
                        fecha == null
                            ? pedido.estado.valor.toUpperCase()
                            : '${pedido.estado.valor.toUpperCase()}  ·  ${fechaCorta(fecha).toUpperCase()}',
                        style: AppTextos.etiquetaSuave.copyWith(fontSize: 9.5, color: colorEstadoPedido(pedido.estado)),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.salvia),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Color colorEstadoPedido(EstadoPedido estado) => switch (estado) {
      EstadoPedido.pendiente => AppColors.warning,
      EstadoPedido.enProceso => AppColors.info,
      EstadoPedido.terminado => AppColors.success,
      EstadoPedido.entregado => AppColors.textGrey,
    };

class _SinPedidos extends StatelessWidget {
  final VoidCallback onExplorar;

  const _SinPedidos({required this.onExplorar});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.lino),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          const Icon(Icons.checkroom_outlined, color: AppColors.salvia, size: 30),
          const SizedBox(height: 8),
          const Text('Aún no tienes encargos en curso', style: AppTextos.subtitulo),
          const SizedBox(height: 4),
          const Text(
            'Encuentra un taller y pide tu primera prenda a medida.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textGrey),
          ),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onExplorar, child: const Text('EXPLORAR TALLERES')),
        ],
      ),
    );
  }
}

/// Franja final con la frase de la marca y el consejo del día.
class _Frase extends StatelessWidget {
  final String consejo;

  const _Frase({required this.consejo});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: AppColors.lino, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          const Icon(Icons.content_cut_rounded, color: AppColors.salvia, size: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'VÍSTETE A TU MEDIDA.\nVIVE CON ESTILO.',
                  style: TextStyle(
                    fontFamily: AppFuentes.titulos,
                    fontSize: 16,
                    height: 1.15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.8,
                    color: AppColors.musgo,
                  ),
                ),
                const SizedBox(height: 6),
                Text(consejo, style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Cita próxima del cliente: el día en grande, qué es y en qué taller.
class _FilaCita extends StatelessWidget {
  final Cita cita;
  final VoidCallback onTap;

  const _FilaCita({required this.cita, required this.onTap});

  static const _meses = ['ENE', 'FEB', 'MAR', 'ABR', 'MAY', 'JUN', 'JUL', 'AGO', 'SEP', 'OCT', 'NOV', 'DIC'];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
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
                Container(
                  width: 54,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(color: AppColors.musgo, borderRadius: BorderRadius.circular(10)),
                  child: Column(
                    children: [
                      Text('${cita.inicio.day}',
                          style: AppTextos.subtitulo.copyWith(color: AppColors.marfil, fontSize: 22, height: 1)),
                      Text(_meses[cita.inicio.month - 1],
                          style: AppTextos.etiquetaSuave.copyWith(color: AppColors.eucalipto, fontSize: 9)),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(cita.tipo.etiqueta.toUpperCase(),
                          style: AppTextos.etiqueta.copyWith(fontSize: 11, letterSpacing: 1.1)),
                      const SizedBox(height: 3),
                      Text('${cita.tallerNombre ?? 'Taller'} · ${textoHora(cita.inicio)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
    );
  }
}
