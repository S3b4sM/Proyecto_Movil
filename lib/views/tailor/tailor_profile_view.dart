import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../controllers/tailor_profile_controller.dart';
import '../../core/app_colors.dart';
import '../../core/formatos.dart';
import '../../models/prenda.dart';
import '../../models/servicio_taller.dart';
import '../../models/taller.dart';
import '../../shared/widgets/resenas_widgets.dart';
import '../../shared/widgets/visor_fotos.dart';
import '../auth/auth_gate.dart';
import 'negocio/catalogo_view.dart';
import 'negocio/negocio_sheets.dart';

/// "Mi Negocio": perfil público del taller. Portada, logo, datos, horario,
/// servicios, catálogo de trabajos y fotos del negocio. Cualquier miembro
/// del taller lo edita y todo se actualiza en tiempo real.
///
/// Con [vistaCliente] es el perfil que ve un cliente (desde el mapa): solo
/// lectura, sin menú y con [pie] al final (sus botones de acción).
class TailorProfileView extends StatefulWidget {
  final String tallerId;
  final bool vistaCliente;
  final Widget? pie;

  /// Botones extra en la barra (p. ej. Finanzas para recepción).
  final List<Widget> accionesExtra;

  const TailorProfileView({
    super.key,
    required this.tallerId,
    this.vistaCliente = false,
    this.pie,
    this.accionesExtra = const [],
  });

  @override
  State<TailorProfileView> createState() => _TailorProfileViewState();
}

class _TailorProfileViewState extends State<TailorProfileView> {
  late final TailorProfileController _controller;

  RealtimeChannel? _canal;
  Timer? _recargaPendiente;

  @override
  void initState() {
    super.initState();
    _controller = TailorProfileController(tallerId: widget.tallerId)..cargar();
    _escucharCambios();
  }

  @override
  void dispose() {
    _recargaPendiente?.cancel();
    final canal = _canal;
    if (canal != null) Supabase.instance.client.removeChannel(canal);
    _controller.dispose();
    super.dispose();
  }

  /// Recarga sin parpadeo cuando otro miembro cambia el taller, sus
  /// servicios o su catálogo
  void _escucharCambios() {
    void programar() {
      _recargaPendiente?.cancel();
      _recargaPendiente = Timer(
        const Duration(milliseconds: 400),
        () => _controller.cargar(silencioso: true),
      );
    }

    PostgresChangeFilter porTaller(String columna) => PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: columna,
          value: widget.tallerId,
        );

    _canal = Supabase.instance.client
        .channel('mi-negocio-${widget.tallerId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'talleres',
          filter: porTaller('id'),
          callback: (_) => programar(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'servicios_taller',
          filter: porTaller('taller_id'),
          callback: (_) => programar(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'catalogo_prendas',
          filter: porTaller('taller_id'),
          callback: (_) => programar(),
        )
        .subscribe();
  }

  // ==========================================
  // ACCIONES
  // ==========================================

  void _aviso(String? error, String exito) {
    if (mounted) mostrarAviso(context, error, exito);
  }

  Future<void> _opcionesPortada() async {
    final accion = await mostrarOpcionesFoto(
      context,
      titulo: 'Foto de portada',
      tieneFoto: _controller.taller?.bannerUrl != null,
    );
    if (accion == AccionFoto.cambiar) {
      final imagen = await elegirImagen();
      if (imagen == null) return;
      _aviso(await _controller.cambiarBanner(imagen), 'Portada actualizada');
    } else if (accion == AccionFoto.eliminar && mounted) {
      if (!await confirmarEliminar(context, 'Eliminar portada', 'Se quitará la foto de portada.')) return;
      _aviso(await _controller.quitarBanner(), 'Portada eliminada');
    }
  }

  Future<void> _opcionesLogo() async {
    final accion = await mostrarOpcionesFoto(
      context,
      titulo: 'Logo del taller',
      tieneFoto: _controller.taller?.logoUrl != null,
    );
    if (accion == AccionFoto.cambiar) {
      final imagen = await elegirImagen();
      if (imagen == null) return;
      _aviso(await _controller.cambiarLogo(imagen), 'Logo actualizado');
    } else if (accion == AccionFoto.eliminar && mounted) {
      if (!await confirmarEliminar(context, 'Eliminar logo', 'Se mostrarán unas tijeras en su lugar.')) return;
      _aviso(await _controller.quitarLogo(), 'Logo eliminado');
    }
  }

  Future<void> _agregarFotoNegocio() async {
    final imagen = await elegirImagen();
    if (imagen == null) return;
    _aviso(await _controller.agregarFoto(imagen), 'Foto agregada');
  }

  Future<void> _quitarFotoNegocio(String url) async {
    if (!await confirmarEliminar(context, 'Eliminar foto', 'Se quitará esta foto del negocio.')) return;
    _aviso(await _controller.quitarFoto(url), 'Foto eliminada');
  }

  void _abrirCatalogo() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CatalogoView(controller: _controller)),
    );
  }

  Future<void> _cerrarSesion() async {
    final navigator = Navigator.of(context, rootNavigator: true);
    await _controller.cerrarSesion();
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthGate()),
      (route) => false,
    );
  }

  // ==========================================
  // BUILD
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: AppColors.fondo,
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            centerTitle: true,
            foregroundColor: AppColors.textoOscuro,
            title: Text(
              widget.vistaCliente ? (_controller.taller?.name ?? 'Taller') : 'Mi Negocio',
              style: const TextStyle(
                fontFamily: 'Cormorant',
                color: AppColors.textoOscuro,
                fontWeight: FontWeight.bold,
              ),
            ),
            actions: [
              ...widget.accionesExtra,
              if (!widget.vistaCliente)
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_horiz, color: AppColors.textoOscuro),
                onSelected: (opcion) {
                  if (opcion == 'catalogo') _abrirCatalogo();
                  if (opcion == 'cerrar_sesion') _cerrarSesion();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'catalogo',
                    child: Row(children: [
                      Icon(Icons.photo_library_outlined, size: 20),
                      SizedBox(width: 12),
                      Text('Ver catálogo'),
                    ]),
                  ),
                  PopupMenuItem(
                    value: 'cerrar_sesion',
                    child: Row(children: [
                      Icon(Icons.logout, color: AppColors.error, size: 20),
                      SizedBox(width: 12),
                      Text('Cerrar sesión'),
                    ]),
                  ),
                ],
              ),
            ],
          ),
          body: _buildBody(),
        );
      },
    );
  }

  Widget _buildBody() {
    final taller = _controller.taller;

    if (_controller.cargando && taller == null) {
      return const Center(child: CircularProgressIndicator(color: AppColors.verde));
    }
    if (taller == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 48, color: AppColors.textoGris),
              const SizedBox(height: 12),
              Text(
                _controller.errorCarga ?? 'No se pudo cargar el negocio',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textoGris),
              ),
              TextButton(onPressed: _controller.cargar, child: const Text('Reintentar')),
            ],
          ),
        ),
      );
    }

    final editar = !widget.vistaCliente && _controller.puedeEditar;
    // Al cliente no se le muestran las secciones que el taller dejó vacías
    final cliente = widget.vistaCliente;
    return Stack(
      children: [
        RefreshIndicator(
          color: AppColors.verde,
          onRefresh: () => _controller.cargar(silencioso: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              _buildEncabezado(taller, editar),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildDatos(taller, editar),
                    if (editar) _buildAvance(),
                    const SizedBox(height: 22),
                    _buildHorario(taller, editar),
                    if (!cliente || _controller.servicios.isNotEmpty) ...[
                      const SizedBox(height: 26),
                      _buildServicios(editar),
                    ],
                    if (!cliente || _controller.catalogo.isNotEmpty) ...[
                      const SizedBox(height: 26),
                      _buildCatalogo(editar),
                    ],
                    if (!cliente || _controller.galeria.isNotEmpty) ...[
                      const SizedBox(height: 26),
                      _buildFotosNegocio(editar),
                    ],
                    const SizedBox(height: 26),
                    SeccionResenasTaller(
                      tallerId: widget.tallerId,
                      titulo: cliente ? 'Lo que dicen los clientes' : 'Tus reseñas',
                    ),
                    if (widget.pie != null) ...[
                      const SizedBox(height: 26),
                      widget.pie!,
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_controller.guardando || _controller.subiendoFoto)
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: LinearProgressIndicator(color: AppColors.verde, minHeight: 3),
          ),
      ],
    );
  }

  // ==========================================
  // ENCABEZADO: PORTADA Y LOGO
  // ==========================================
  Widget _buildEncabezado(Taller taller, bool editar) {
    const altoPortada = 190.0;
    const tamLogo = 92.0;

    return SizedBox(
      height: altoPortada + tamLogo / 2 + 6,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Portada
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: altoPortada,
            child: GestureDetector(
              onTap: editar ? _opcionesPortada : null,
              child: taller.bannerUrl != null
                  ? Image.network(
                      taller.bannerUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _portadaVacia(editar),
                    )
                  : _portadaVacia(editar),
            ),
          ),
          if (_controller.subiendoBanner)
            const Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: altoPortada,
              child: ColoredBox(
                color: Colors.black38,
                child: Center(child: CircularProgressIndicator(color: Colors.white)),
              ),
            ),
          if (editar)
            Positioned(
              right: 14,
              top: 14,
              child: _botonFlotante(Icons.photo_camera_outlined, 'Portada', _opcionesPortada),
            ),
          // Logo
          Positioned(
            left: 20,
            top: altoPortada - tamLogo / 2,
            child: GestureDetector(
              onTap: editar ? _opcionesLogo : null,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: tamLogo,
                    height: tamLogo,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.gold,
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 12, offset: const Offset(0, 4)),
                      ],
                    ),
                    child: ClipOval(
                      child: Container(
                        color: AppColors.verde,
                        child: taller.logoUrl != null
                            ? Image.network(
                                taller.logoUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => const Icon(Icons.content_cut, color: Colors.white, size: 36),
                              )
                            : const Icon(Icons.content_cut, color: Colors.white, size: 36),
                      ),
                    ),
                  ),
                  if (_controller.subiendoLogo)
                    const Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: Colors.black38, shape: BoxShape.circle),
                        child: Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5)),
                      ),
                    ),
                  if (editar)
                    Positioned(
                      right: -2,
                      bottom: 2,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppColors.gold,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(Icons.photo_camera, size: 14, color: AppColors.verde),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _portadaVacia(bool editar) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primaryGreen, AppColors.accentGreen],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.storefront_outlined, size: 44, color: Colors.white.withValues(alpha: 0.7)),
            if (editar) ...[
              const SizedBox(height: 6),
              Text(
                'Toca para agregar una portada',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12.5),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _botonFlotante(IconData icono, String texto, VoidCallback onTap) {
    return Material(
      color: Colors.black.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icono, size: 16, color: Colors.white),
              const SizedBox(width: 6),
              Text(texto, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // DATOS DEL NEGOCIO
  // ==========================================
  Widget _buildDatos(Taller taller, bool editar) {
    final abierto = taller.horario.abiertoEn(DateTime.now());
    final descripcion = (taller.description ?? '').trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          taller.name,
          style: const TextStyle(
            fontFamily: 'Cormorant',
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: AppColors.textoOscuro,
          ),
        ),
        if ((taller.specialty ?? '').trim().isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(taller.specialty!, style: const TextStyle(fontSize: 14, color: AppColors.textoGris)),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (taller.horario.configurado)
              _chip(
                abierto ? Icons.circle : Icons.circle_outlined,
                abierto ? 'Abierto ahora' : 'Cerrado ahora',
                color: abierto ? AppColors.success : AppColors.textoGris,
                fondo: abierto ? AppColors.successLight : AppColors.mutedBg,
              ),
            if (taller.yearsExperience > 0)
              _chip(Icons.workspace_premium_outlined,
                  '${taller.yearsExperience} ${taller.yearsExperience == 1 ? 'año' : 'años'} de experiencia'),
            if ((taller.address ?? '').trim().isNotEmpty) _chip(Icons.location_on_outlined, taller.address!),
            if ((taller.phone ?? '').trim().isNotEmpty) _chip(Icons.phone_outlined, taller.phone!),
          ],
        ),
        if (descripcion.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(descripcion, style: const TextStyle(fontSize: 13.5, height: 1.45, color: AppColors.textoOscuro)),
        ],
        if (editar) ...[
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                final ok = await mostrarEditarNegocio(context, _controller);
                if (ok == true) _aviso(null, 'Perfil actualizado');
              },
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Editar perfil', style: TextStyle(fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.verde,
                side: const BorderSide(color: AppColors.verde),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _chip(IconData icono, String texto, {Color color = AppColors.textoGris, Color fondo = Colors.white}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borde),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 14, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              texto,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: color == AppColors.textoGris ? AppColors.textoOscuro : color),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // AVANCE DEL PERFIL
  // ==========================================
  Widget _buildAvance() {
    final avance = _controller.avancePerfil;
    if (avance >= 1) return const SizedBox.shrink();
    final siguiente = _controller.pasosPerfil.firstWhere((p) => !p.$1).$2;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 46,
              height: 46,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: avance,
                    strokeWidth: 4.5,
                    backgroundColor: AppColors.gold.withValues(alpha: 0.2),
                    valueColor: const AlwaysStoppedAnimation(AppColors.goldDark),
                  ),
                  Center(
                    child: Text(
                      '${(avance * 100).round()}%',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.goldDark),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Completa el perfil de tu negocio',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textoOscuro),
                  ),
                  const SizedBox(height: 2),
                  Text('Siguiente: ${siguiente.toLowerCase()}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textoGris)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // HORARIO
  // ==========================================
  Widget _buildHorario(Taller taller, bool editar) {
    final horario = taller.horario;
    final hoy = DateTime.now().weekday - 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _titulo(
          'Horario de atención',
          accion: editar ? (horario.configurado ? 'Editar' : 'Configurar') : null,
          onAccion: () async {
            final ok = await mostrarEditarHorario(context, _controller);
            if (ok == true) _aviso(null, 'Horario actualizado');
          },
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borde),
          ),
          child: !horario.configurado
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                      widget.vistaCliente
                          ? 'El taller aún no publica su horario.'
                          : 'Aún no has configurado el horario.',
                      style: const TextStyle(color: AppColors.textoGris)),
                )
              : Column(
                  children: [
                    for (var i = 0; i < HorarioTaller.dias.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Text(
                              HorarioTaller.nombres[i],
                              style: TextStyle(
                                fontWeight: i == hoy ? FontWeight.bold : FontWeight.normal,
                                color: i == hoy ? AppColors.verde : AppColors.textoOscuro,
                              ),
                            ),
                            if (i == hoy) ...[
                              const SizedBox(width: 6),
                              const Text('· Hoy', style: TextStyle(fontSize: 12, color: AppColors.verde)),
                            ],
                            const Spacer(),
                            Text(
                              horario.franjas[HorarioTaller.dias[i]] == null
                                  ? 'Cerrado'
                                  : '${horario.franjas[HorarioTaller.dias[i]]!.abre} – ${horario.franjas[HorarioTaller.dias[i]]!.cierra}',
                              style: TextStyle(
                                fontWeight: i == hoy ? FontWeight.bold : FontWeight.normal,
                                color: horario.franjas[HorarioTaller.dias[i]] == null
                                    ? AppColors.textoGris
                                    : AppColors.textoOscuro,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 12),
        _tarjetaAnticipacion(taller, editar),
      ],
    );
  }

  /// Con cuántos días como mínimo se puede pedir una prenda: los días
  /// anteriores quedan bloqueados en los calendarios de pedidos.
  Widget _tarjetaAnticipacion(Taller taller, bool editar) {
    final dias = taller.diasAnticipacion;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: editar ? _editarAnticipacion : null,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borde),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.event_busy_outlined, color: AppColors.goldDark),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Anticipación para pedidos',
                      style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textoOscuro),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      dias == 0
                          ? 'Sin mínimo: se puede entregar desde hoy'
                          : '${textoAnticipacion(dias)}. Hoy se puede pedir para el ${fechaCorta(primeraFechaEntrega(dias))} en adelante',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textoGris),
                    ),
                  ],
                ),
              ),
              if (editar) ...[
                const SizedBox(width: 8),
                Text(
                  dias == 0 ? 'Configurar' : '$dias ${dias == 1 ? 'día' : 'días'}',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.verde),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.textoGris),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editarAnticipacion() async {
    final dias = await mostrarEditarAnticipacion(context, _controller.taller?.diasAnticipacion ?? 0);
    if (dias == null) return;
    _aviso(
      await _controller.guardarDiasAnticipacion(dias),
      dias == 0 ? 'Sin días mínimos de anticipación' : 'Ahora los pedidos son con mínimo $dias ${dias == 1 ? 'día' : 'días'}',
    );
  }

  // ==========================================
  // SERVICIOS
  // ==========================================
  Widget _buildServicios(bool editar) {
    final servicios = _controller.servicios;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _titulo(
          'Servicios',
          accion: editar ? 'Agregar' : null,
          onAccion: () => _servicio(),
        ),
        const SizedBox(height: 10),
        if (servicios.isEmpty)
          _vacio(Icons.design_services_outlined, 'Agrega los servicios que ofrece tu taller.',
              accion: editar ? 'Agregar servicio' : null, onAccion: () => _servicio())
        else
          SizedBox(
            height: 132,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: servicios.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, i) => _tarjetaServicio(servicios[i], editar),
            ),
          ),
      ],
    );
  }

  Future<void> _servicio([ServicioTaller? existente]) async {
    final ok = await mostrarServicioSheet(context, _controller, existente: existente);
    if (ok == true) _aviso(null, existente == null ? 'Servicio agregado' : 'Servicios actualizados');
  }

  Widget _tarjetaServicio(ServicioTaller servicio, bool editar) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: editar ? () => _servicio(servicio) : null,
        child: Container(
          width: 160,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borde),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppColors.verdeSuave,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.checkroom_outlined, size: 18, color: AppColors.verde),
                  ),
                  const Spacer(),
                  if (editar) const Icon(Icons.edit_outlined, size: 16, color: AppColors.textoGris),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                servicio.nombre,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textoOscuro, height: 1.2),
              ),
              const Spacer(),
              Text(
                servicio.precioDesde == null ? 'A convenir' : 'Desde ${moneda(servicio.precioDesde!)}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.verde),
              ),
              if ((servicio.duracion ?? '').isNotEmpty)
                Text(servicio.duracion!, style: const TextStyle(fontSize: 11.5, color: AppColors.textoGris)),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // CATÁLOGO (vista previa)
  // ==========================================
  Widget _buildCatalogo(bool editar) {
    final trabajos = _controller.catalogo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _titulo(
          'Catálogo',
          contador: trabajos.isEmpty ? null : trabajos.length,
          accion: 'Ver todo',
          onAccion: _abrirCatalogo,
        ),
        const SizedBox(height: 4),
        const Text('Trabajos que ya realizaste', style: TextStyle(fontSize: 12.5, color: AppColors.textoGris)),
        const SizedBox(height: 10),
        if (trabajos.isEmpty)
          _vacio(Icons.photo_library_outlined, 'Muestra a tus clientes las prendas que ya hiciste.',
              accion: editar ? 'Subir primer trabajo' : null,
              onAccion: () async {
                final ok = await mostrarTrabajoCatalogo(context, _controller);
                if (ok == true) _aviso(null, 'Trabajo agregado al catálogo');
              })
        else
          SizedBox(
            height: 168,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: trabajos.length.clamp(0, 8),
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, i) => _miniaturaTrabajo(trabajos[i]),
            ),
          ),
      ],
    );
  }

  Widget _miniaturaTrabajo(Prenda trabajo) {
    return GestureDetector(
      onTap: _abrirCatalogo,
      child: SizedBox(
        width: 118,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 118,
                height: 124,
                child: trabajo.imagenUrl == null
                    ? Container(
                        color: AppColors.verdeSuave,
                        child: const Icon(Icons.checkroom_outlined, color: AppColors.verde),
                      )
                    : Image.network(trabajo.imagenUrl!, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              trabajo.nombre,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textoOscuro),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // FOTOS DEL NEGOCIO
  // ==========================================
  Widget _buildFotosNegocio(bool editar) {
    final fotos = _controller.galeria;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _titulo(
          'Fotos del negocio',
          contador: fotos.isEmpty ? null : fotos.length,
          accion: editar ? 'Agregar' : null,
          onAccion: _agregarFotoNegocio,
        ),
        const SizedBox(height: 10),
        if (fotos.isEmpty)
          _vacio(Icons.add_a_photo_outlined, 'Muestra tu local, tu equipo y tu forma de trabajar.',
              accion: editar ? 'Subir foto' : null, onAccion: _agregarFotoNegocio)
        else
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            children: [
              for (var i = 0; i < fotos.length; i++)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      GestureDetector(
                        onTap: () => abrirVisorFotos(context, fotos, i),
                        child: Image.network(fotos[i], fit: BoxFit.cover),
                      ),
                      if (editar)
                        Positioned(
                          right: 4,
                          top: 4,
                          child: Material(
                            color: Colors.black54,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => _quitarFotoNegocio(fotos[i]),
                              child: const Padding(
                                padding: EdgeInsets.all(5),
                                child: Icon(Icons.close, size: 15, color: Colors.white),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }

  // ==========================================
  // AUXILIARES
  // ==========================================

  Widget _titulo(String texto, {int? contador, String? accion, VoidCallback? onAccion}) {
    return Row(
      children: [
        Text(
          texto,
          style: const TextStyle(
            fontFamily: 'Cormorant',
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.textoOscuro,
          ),
        ),
        if (contador != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: AppColors.verdeSuave, borderRadius: BorderRadius.circular(12)),
            child: Text('$contador',
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.verde)),
          ),
        ],
        const Spacer(),
        if (accion != null)
          TextButton(
            onPressed: onAccion,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.verde,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 32),
            ),
            child: Text(accion, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
      ],
    );
  }

  Widget _vacio(IconData icono, String texto, {String? accion, VoidCallback? onAccion}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borde),
      ),
      child: Column(
        children: [
          Icon(icono, size: 32, color: AppColors.verde),
          const SizedBox(height: 8),
          Text(texto, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textoGris)),
          if (accion != null) ...[
            const SizedBox(height: 10),
            FilledButton(
              onPressed: onAccion,
              style: FilledButton.styleFrom(backgroundColor: AppColors.verde),
              child: Text(accion),
            ),
          ],
        ],
      ),
    );
  }
}
