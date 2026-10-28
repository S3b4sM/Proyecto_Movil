import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../controllers/sastre_perfil_controller.dart';
import '../../../core/app_colors.dart';
import '../../../core/formatos.dart';
import '../../../models/pedido.dart';
import '../../../models/prenda.dart';
import '../../../models/taller.dart';
import '../../../models/usuario.dart';
import '../../../services/perfil_service.dart' show FotoPerfil;
import 'cambiar_contrasena_sheet.dart';
import 'editar_mi_perfil_sheet.dart';
import 'trabajo_detalle_sheet.dart';
import 'trabajo_sheet.dart';

/// Pestaña Perfil del sastre o recepcionista: su perfil y fotos, el
/// resumen de pedidos, el catálogo de trabajos del taller y su cuenta.
class SastrePerfilView extends StatefulWidget {
  final String tallerId;
  final AppRole rol;

  /// Abre la pestaña Pedidos filtrada: un estado, o null para los activos.
  final ValueChanged<EstadoPedido?>? onVerPedidos;

  /// Solo para pruebas y vistas previas.
  final SastrePerfilController? controller;

  const SastrePerfilView({
    super.key,
    required this.tallerId,
    required this.rol,
    this.onVerPedidos,
    this.controller,
  });

  @override
  State<SastrePerfilView> createState() => _SastrePerfilViewState();
}

class _SastrePerfilViewState extends State<SastrePerfilView> {
  late final SastrePerfilController _controller;
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ??
        SastrePerfilController(tallerId: widget.tallerId, rol: widget.rol);
    _controller.cargar();
  }

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  void _aviso(String texto, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: error ? AppColors.error : AppColors.verde,
      ),
    );
  }

  Future<void> _cambiarFoto(FotoPerfil tipo) async {
    final imagen = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: tipo == FotoPerfil.portada ? 1600 : 800,
    );
    if (imagen == null) return;
    final error = await _controller.cambiarFoto(tipo, imagen);
    if (!mounted) return;
    _aviso(
      error ??
          (tipo == FotoPerfil.avatar
              ? 'Foto de perfil actualizada'
              : 'Portada actualizada'),
      error: error != null,
    );
  }

  Future<void> _editarPerfil() async {
    final guardado = await mostrarEditarMiPerfil(context, _controller);
    if (guardado == true && mounted) _aviso('Perfil actualizado');
  }

  Future<void> _cambiarContrasena() async {
    final cambiada = await mostrarCambiarContrasena(context, _controller);
    if (cambiada == true && mounted) _aviso('Contraseña actualizada');
  }

  Future<void> _nuevoTrabajo() async {
    final guardado = await mostrarTrabajoSheet(context, _controller);
    if (guardado == true && mounted) _aviso('Trabajo agregado al catálogo');
  }

  Future<void> _verTrabajo(Prenda trabajo) async {
    final resultado = await mostrarTrabajoDetalle(context, _controller, trabajo);
    if (resultado != null && mounted) _aviso(resultado);
  }

  Future<void> _cerrarSesion() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('¿Seguro que quieres salir de tu cuenta?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    final navigator = Navigator.of(context, rootNavigator: true);
    await _controller.cerrarSesion();
    // AuthGate muestra el login al detectar que no hay sesión
    navigator.pushNamedAndRemoveUntil('/login', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fondo,
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final perfil = _controller.perfil;
          final taller = _controller.taller;

          if (_controller.cargando && perfil == null) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.verde),
            );
          }
          if (perfil == null || taller == null) {
            return _Error(
              mensaje: _controller.errorCarga ?? 'No se pudo cargar tu perfil.',
              onReintentar: _controller.cargar,
            );
          }

          return RefreshIndicator(
            onRefresh: _controller.cargar,
            color: AppColors.verde,
            child: ListView(
              padding: EdgeInsets.zero,
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                _Cabecera(
                  perfil: perfil,
                  taller: taller,
                  rol: widget.rol,
                  subiendoAvatar: _controller.subiendoAvatar,
                  subiendoPortada: _controller.subiendoPortada,
                  onCambiarAvatar: () => _cambiarFoto(FotoPerfil.avatar),
                  onCambiarPortada: () => _cambiarFoto(FotoPerfil.portada),
                ),
                _Centrado(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Resumen(
                          controller: _controller,
                          onVerPedidos: widget.onVerPedidos,
                        ),
                        const SizedBox(height: 16),
                        _TarjetaMiInfo(perfil: perfil, onEditar: _editarPerfil),
                        const SizedBox(height: 16),
                        _TarjetaTaller(taller: taller),
                        const SizedBox(height: 24),
                        _TituloSeccion(
                          'Catálogo de trabajos',
                          detalle: _controller.catalogo.isEmpty
                              ? null
                              : '${_controller.catalogo.length}',
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Lo que ven los clientes del taller: tus trabajos, '
                          'con foto y precio de referencia.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textoGris,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _Catalogo(
                          controller: _controller,
                          onAgregar: _nuevoTrabajo,
                          onVer: _verTrabajo,
                        ),
                        const SizedBox(height: 24),
                        const _TituloSeccion('Cuenta'),
                        const SizedBox(height: 10),
                        _TarjetaCuenta(
                          onEditar: _editarPerfil,
                          onContrasena: _cambiarContrasena,
                          onCerrarSesion: _cerrarSesion,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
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

class _Tarjeta extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _Tarjeta({required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borde),
      ),
      child: child,
    );
  }
}

class _TituloSeccion extends StatelessWidget {
  final String texto;
  final String? detalle;

  const _TituloSeccion(this.texto, {this.detalle});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          texto,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppColors.textoOscuro,
          ),
        ),
        if (detalle != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            decoration: BoxDecoration(
              color: AppColors.verdeSuave,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              detalle!,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.verde,
              ),
            ),
          ),
        ],
      ],
    );
  }
}


/// Portada (personal, la del taller o el degradado de la marca) con botón
/// para cambiarla, avatar con foto o iniciales, nombre y rol.
class _Cabecera extends StatelessWidget {
  final Usuario perfil;
  final Taller taller;
  final AppRole rol;
  final bool subiendoAvatar;
  final bool subiendoPortada;
  final VoidCallback onCambiarAvatar;
  final VoidCallback onCambiarPortada;

  const _Cabecera({
    required this.perfil,
    required this.taller,
    required this.rol,
    required this.subiendoAvatar,
    required this.subiendoPortada,
    required this.onCambiarAvatar,
    required this.onCambiarPortada,
  });

  @override
  Widget build(BuildContext context) {
    final portada = perfil.portadaUrl ?? taller.bannerUrl;
    final avatar = perfil.avatarUrl;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        Container(
          height: 180,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.verde, AppColors.accentGreen],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            image: portada == null
                ? null
                : DecorationImage(
                    image: NetworkImage(portada),
                    fit: BoxFit.cover,
                    colorFilter: ColorFilter.mode(
                      Colors.black.withValues(alpha: 0.25),
                      BlendMode.darken,
                    ),
                  ),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(width: 48),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        'Mi perfil',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.95),
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  _BotonFoto(
                    tooltip: 'Cambiar portada',
                    subiendo: subiendoPortada,
                    onPressed: onCambiarPortada,
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 128),
          child: Column(
            children: [
              // Avatar: toca para cambiar la foto de perfil
              GestureDetector(
                onTap: subiendoAvatar ? null : onCambiarAvatar,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 104,
                      height: 104,
                      decoration: BoxDecoration(
                        color: AppColors.verdeSuave,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                        image: avatar == null
                            ? null
                            : DecorationImage(
                                image: NetworkImage(avatar),
                                fit: BoxFit.cover,
                              ),
                      ),
                      alignment: Alignment.center,
                      child: subiendoAvatar
                          ? const CircularProgressIndicator(
                              color: AppColors.verde,
                            )
                          : avatar == null
                              ? Text(
                                  perfil.iniciales,
                                  style: const TextStyle(
                                    fontSize: 34,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.verde,
                                  ),
                                )
                              : null,
                    ),
                    Positioned(
                      right: 0,
                      bottom: 4,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: AppColors.verde,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2.5),
                        ),
                        child: const Icon(
                          Icons.photo_camera,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  perfil.fullName.isEmpty ? 'Sin nombre' : perfil.fullName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textoOscuro,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.verde,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          rol == AppRole.receptionist
                              ? Icons.support_agent
                              : Icons.content_cut,
                          size: 14,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          rol.etiqueta,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.storefront_outlined,
                        size: 16,
                        color: AppColors.textoGris,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        taller.name,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textoGris,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Botón redondo semitransparente de cámara sobre la portada.
class _BotonFoto extends StatelessWidget {
  final String tooltip;
  final bool subiendo;
  final VoidCallback onPressed;

  const _BotonFoto({
    required this.tooltip,
    required this.subiendo,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.3),
      shape: const CircleBorder(),
      child: subiendo
          ? const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
            )
          : IconButton(
              tooltip: tooltip,
              onPressed: onPressed,
              icon: const Icon(Icons.photo_camera_outlined, color: Colors.white),
            ),
    );
  }
}

/// Tres cifras del trabajo del taller; al tocarlas abren Pedidos filtrado.
class _Resumen extends StatelessWidget {
  final SastrePerfilController controller;
  final ValueChanged<EstadoPedido?>? onVerPedidos;

  const _Resumen({required this.controller, this.onVerPedidos});

  @override
  Widget build(BuildContext context) {
    final ver = onVerPedidos;
    return Row(
      children: [
        _Cifra(
          valor: controller.pedidosActivos,
          etiqueta: 'Activos',
          icono: Icons.assignment_outlined,
          color: AppColors.verde,
          onTap: ver == null ? null : () => ver(null),
        ),
        const SizedBox(width: 10),
        _Cifra(
          valor: controller.contar(EstadoPedido.enProceso),
          etiqueta: 'En proceso',
          icono: Icons.content_cut,
          color: const Color(0xFF2563EB),
          onTap: ver == null ? null : () => ver(EstadoPedido.enProceso),
        ),
        const SizedBox(width: 10),
        _Cifra(
          valor: controller.contar(EstadoPedido.terminado),
          etiqueta: 'Listos',
          icono: Icons.check_circle_outline,
          color: const Color(0xFF059669),
          onTap: ver == null ? null : () => ver(EstadoPedido.terminado),
        ),
      ],
    );
  }
}

class _Cifra extends StatelessWidget {
  final int valor;
  final String etiqueta;
  final IconData icono;
  final Color color;
  final VoidCallback? onTap;

  const _Cifra({
    required this.valor,
    required this.etiqueta,
    required this.icono,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.borde),
            ),
            child: Column(
              children: [
                Icon(icono, size: 20, color: color),
                const SizedBox(height: 6),
                Text(
                  '$valor',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textoOscuro,
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        etiqueta,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textoGris,
                        ),
                      ),
                    ),
                    if (onTap != null)
                      const Icon(
                        Icons.chevron_right,
                        size: 14,
                        color: AppColors.textoGris,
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
}

class _Dato extends StatelessWidget {
  final IconData icono;
  final String etiqueta;
  final String? valor;

  const _Dato({required this.icono, required this.etiqueta, this.valor});

  @override
  Widget build(BuildContext context) {
    final vacio = valor == null || valor!.trim().isEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.fondo,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icono, size: 18, color: AppColors.verde),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  etiqueta,
                  style: const TextStyle(fontSize: 12, color: AppColors.textoGris),
                ),
                const SizedBox(height: 1),
                Text(
                  vacio ? 'Sin registrar' : valor!,
                  style: TextStyle(
                    fontSize: 14,
                    color: vacio ? AppColors.textoGris : AppColors.textoOscuro,
                    fontStyle: vacio ? FontStyle.italic : FontStyle.normal,
                    fontWeight: vacio ? FontWeight.normal : FontWeight.w500,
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

class _TarjetaMiInfo extends StatelessWidget {
  final Usuario perfil;
  final VoidCallback onEditar;

  const _TarjetaMiInfo({required this.perfil, required this.onEditar});

  @override
  Widget build(BuildContext context) {
    return _Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Mi información',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textoOscuro,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onEditar,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.verde,
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Editar'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          _Dato(icono: Icons.mail_outline, etiqueta: 'Correo', valor: perfil.email),
          _Dato(icono: Icons.phone_outlined, etiqueta: 'Teléfono', valor: perfil.phone),
          _Dato(icono: Icons.location_city_outlined, etiqueta: 'Ciudad', valor: perfil.city),
          _Dato(
            icono: Icons.event_available_outlined,
            etiqueta: 'En Modistapp desde',
            valor: fechaConAnio(perfil.createdAt.toLocal()),
          ),
        ],
      ),
    );
  }
}

class _TarjetaTaller extends StatelessWidget {
  final Taller taller;

  const _TarjetaTaller({required this.taller});

  @override
  Widget build(BuildContext context) {
    final anios = taller.yearsExperience;

    return _Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.verde,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.storefront, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Taller donde trabajas',
                      style: TextStyle(fontSize: 12, color: AppColors.textoGris),
                    ),
                    Text(
                      taller.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textoOscuro,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (taller.description != null) ...[
            const SizedBox(height: 12),
            Text(
              taller.description!,
              style: const TextStyle(
                fontSize: 14,
                height: 1.4,
                color: AppColors.textoOscuro,
              ),
            ),
          ],
          const SizedBox(height: 8),
          _Dato(
            icono: Icons.checkroom_outlined,
            etiqueta: 'Especialidad',
            valor: taller.specialty,
          ),
          _Dato(
            icono: Icons.workspace_premium_outlined,
            etiqueta: 'Experiencia',
            valor: anios <= 0
                ? null
                : anios == 1
                    ? '1 año'
                    : '$anios años',
          ),
          _Dato(icono: Icons.location_on_outlined, etiqueta: 'Dirección', valor: taller.address),
          _Dato(icono: Icons.call_outlined, etiqueta: 'Teléfono del taller', valor: taller.phone),
        ],
      ),
    );
  }
}


/// Catálogo de trabajos en cuadrícula de 2 columnas. La primera tarjeta
/// sirve para agregar un trabajo (si el rol puede).
class _Catalogo extends StatelessWidget {
  final SastrePerfilController controller;
  final VoidCallback onAgregar;
  final ValueChanged<Prenda> onVer;

  const _Catalogo({
    required this.controller,
    required this.onAgregar,
    required this.onVer,
  });

  @override
  Widget build(BuildContext context) {
    final trabajos = controller.catalogo;
    final puedeAgregar = controller.puedeAgregarTrabajos;

    if (trabajos.isEmpty && !puedeAgregar) {
      return const _Vacio(
        icono: Icons.checkroom_outlined,
        texto: 'El taller aún no tiene trabajos en su catálogo.',
      );
    }

    final total = trabajos.length + (puedeAgregar ? 1 : 0);
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: total,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.78,
      ),
      itemBuilder: (context, i) {
        if (puedeAgregar && i == 0) {
          return _TarjetaAgregar(
            onTap: onAgregar,
            primera: trabajos.isEmpty,
          );
        }
        final trabajo = trabajos[puedeAgregar ? i - 1 : i];
        return _TarjetaTrabajo(
          trabajo: trabajo,
          mio: controller.puedeEditar(trabajo),
          onTap: () => onVer(trabajo),
        );
      },
    );
  }
}

class _TarjetaAgregar extends StatelessWidget {
  final VoidCallback onTap;

  /// Sin trabajos aún: el texto invita a subir el primero.
  final bool primera;

  const _TarjetaAgregar({required this.onTap, required this.primera});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.verdeSuave,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.verde.withValues(alpha: 0.35),
              width: 1.5,
            ),
          ),
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(
                  color: AppColors.verde,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.add_a_photo_outlined,
                    color: Colors.white),
              ),
              const SizedBox(height: 12),
              Text(
                primera ? 'Sube tu primer trabajo' : 'Agregar trabajo',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.verde,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Foto, nombre y precio',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.textoGris),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TarjetaTrabajo extends StatelessWidget {
  final Prenda trabajo;

  /// Lo subió quien mira (puede editarlo).
  final bool mio;
  final VoidCallback onTap;

  const _TarjetaTrabajo({
    required this.trabajo,
    required this.mio,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final imagen = trabajo.imagenUrl;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borde),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      color: AppColors.verdeSuave,
                      child: imagen == null
                          ? const Icon(Icons.checkroom,
                              size: 40, color: AppColors.verde)
                          : Image.network(
                              imagen,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.broken_image_outlined,
                                color: AppColors.verde,
                              ),
                            ),
                    ),
                    if (mio)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Tuyo',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.verde,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trabajo.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textoOscuro,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      trabajo.precioBase > 0
                          ? moneda(trabajo.precioBase)
                          : 'A convenir',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.verde,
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

class _TarjetaCuenta extends StatelessWidget {
  final VoidCallback onEditar;
  final VoidCallback onContrasena;
  final VoidCallback onCerrarSesion;

  const _TarjetaCuenta({
    required this.onEditar,
    required this.onContrasena,
    required this.onCerrarSesion,
  });

  @override
  Widget build(BuildContext context) {
    return _Tarjeta(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          _Opcion(
            icono: Icons.person_outline,
            texto: 'Editar mi información',
            onTap: onEditar,
          ),
          const Divider(height: 1, indent: 60, color: AppColors.borde),
          _Opcion(
            icono: Icons.lock_outline,
            texto: 'Cambiar contraseña',
            onTap: onContrasena,
          ),
          const Divider(height: 1, indent: 60, color: AppColors.borde),
          _Opcion(
            icono: Icons.logout,
            texto: 'Cerrar sesión',
            color: AppColors.error,
            onTap: onCerrarSesion,
          ),
        ],
      ),
    );
  }
}

class _Opcion extends StatelessWidget {
  final IconData icono;
  final String texto;
  final VoidCallback onTap;
  final Color color;

  const _Opcion({
    required this.icono,
    required this.texto,
    required this.onTap,
    this.color = AppColors.textoOscuro,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color == AppColors.error
              ? const Color(0xFFFEE2E2)
              : AppColors.verdeSuave,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icono,
          size: 18,
          color: color == AppColors.error ? AppColors.error : AppColors.verde,
        ),
      ),
      title: Text(
        texto,
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: color),
      ),
      trailing: color == AppColors.error
          ? null
          : const Icon(Icons.chevron_right, color: AppColors.textoGris),
    );
  }
}

class _Vacio extends StatelessWidget {
  final IconData icono;
  final String texto;

  const _Vacio({required this.icono, required this.texto});

  @override
  Widget build(BuildContext context) {
    return _Tarjeta(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: AppColors.verdeSuave,
              shape: BoxShape.circle,
            ),
            child: Icon(icono, color: AppColors.verde),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(color: AppColors.textoGris, height: 1.4),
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
              icon: const Icon(Icons.refresh, color: AppColors.verde),
              label: const Text(
                'Reintentar',
                style: TextStyle(color: AppColors.verde),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
