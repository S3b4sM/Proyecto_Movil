import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../controllers/tailor_profile_controller.dart';
import '../../models/prenda.dart';
import '../../models/taller.dart';
import '../auth/login_view.dart';
import 'edit_taller_profile_view.dart';

const _primaryGreen = Color(0xFF1A4331);

class TailorProfileView extends StatefulWidget {
  final String tallerId;

  const TailorProfileView({
    super.key,
    required this.tallerId,
  });

  @override
  State<TailorProfileView> createState() => _TailorProfileViewState();
}

class _TailorProfileViewState extends State<TailorProfileView> {
  late final TailorProfileController _controller;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _controller = TailorProfileController(tallerId: widget.tallerId)..cargar();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<XFile?> _elegirImagen() {
    return _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1600,
    );
  }

  Future<void> _subirFotoGaleria() async {
    final imagen = await _elegirImagen();
    if (imagen == null) return;
    final error = await _controller.agregarFoto(imagen);
    _mostrarResultado(error, 'Foto agregada a la galería');
  }

  Future<void> _cambiarBanner() async {
    final imagen = await _elegirImagen();
    if (imagen == null) return;
    final error = await _controller.cambiarBanner(imagen);
    _mostrarResultado(error, 'Portada actualizada');
  }

  Future<void> _abrirEdicion() async {
    final guardado = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EditTallerProfileView(controller: _controller),
      ),
    );
    if (guardado == true) _mostrarResultado(null, 'Perfil actualizado');
  }

  Future<void> _cerrarSesion() async {
    final navigator = Navigator.of(context, rootNavigator: true);
    await _controller.cerrarSesion();
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginView()),
      (route) => false,
    );
  }

  void _mostrarResultado(String? error, String mensajeExito) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? mensajeExito),
        backgroundColor: error == null ? _primaryGreen : Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            automaticallyImplyLeading: false,
            title: const Text(
              'Mi Negocio',
              style: TextStyle(
                color: _primaryGreen,
                fontWeight: FontWeight.bold,
              ),
            ),
            centerTitle: true,
            actions: [
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_horiz, color: Colors.black87),
                onSelected: (opcion) {
                  if (opcion == 'cerrar_sesion') _cerrarSesion();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'cerrar_sesion',
                    child: Row(
                      children: [
                        Icon(Icons.logout, color: Colors.red, size: 20),
                        SizedBox(width: 12),
                        Text('Cerrar sesión'),
                      ],
                    ),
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
      return const Center(
        child: CircularProgressIndicator(color: _primaryGreen),
      );
    }

    if (taller == null) {
      return _buildError(_controller.errorCarga ?? 'No se pudo cargar el taller.');
    }

    return RefreshIndicator(
      onRefresh: _controller.cargar,
      color: _primaryGreen,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(taller),
            const SizedBox(height: 40),
            _buildDetalles(taller),
            const SizedBox(height: 24),
            _buildTituloSeccion('Servicios'),
            const SizedBox(height: 12),
            _buildServicios(_controller.servicios),
            const SizedBox(height: 24),
            _buildTituloSeccion(
              'Fotos del negocio',
              accion: _controller.puedeEditar ? _buildBotonSubirFoto() : null,
            ),
            const SizedBox(height: 8),
            _buildGaleria(_controller.galeria),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildError(String mensaje) {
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
              onPressed: _controller.cargar,
              icon: const Icon(Icons.refresh, color: _primaryGreen),
              label: const Text(
                'Reintentar',
                style: TextStyle(color: _primaryGreen),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 1. HEADER: BANNER Y AVATAR SUPERPUESTO
  Widget _buildHeader(Taller taller) {
    final bannerUrl = taller.bannerUrl;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          height: 180,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.grey.shade300,
            image: bannerUrl != null
                ? DecorationImage(
                    image: NetworkImage(bannerUrl),
                    fit: BoxFit.cover,
                  )
                : null,
          ),
          child: bannerUrl == null
              ? const Icon(Icons.store, size: 60, color: Colors.white)
              : null,
        ),
        if (_controller.puedeEditar)
          Positioned(
            right: 12,
            bottom: 12,
            child: Material(
              color: Colors.black.withValues(alpha: 0.5),
              shape: const CircleBorder(),
              child: _controller.subiendoBanner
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
                      tooltip: 'Cambiar portada',
                      icon: const Icon(Icons.photo_camera, color: Colors.white),
                      onPressed: _cambiarBanner,
                    ),
            ),
          ),
        Positioned(
          left: 20,
          bottom: -30,
          child: Container(
            width: 75,
            height: 75,
            decoration: BoxDecoration(
              color: _primaryGreen,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 8,
                )
              ],
            ),
            child: const Icon(
              Icons.content_cut,
              color: Colors.white,
              size: 36,
            ),
          ),
        ),
      ],
    );
  }

  // 2. DETALLES DEL TALLER
  Widget _buildDetalles(Taller taller) {
    final anios = taller.yearsExperience;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            taller.name,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: _primaryGreen,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            taller.specialty ?? 'Sastrería · Diseños a medida',
            style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
          ),
          if (anios > 0) ...[
            const SizedBox(height: 8),
            _buildDato(
              Icons.workspace_premium_outlined,
              anios == 1 ? '1 año de experiencia' : '$anios años de experiencia',
            ),
          ],
          const SizedBox(height: 6),
          _buildDato(
            Icons.location_on_outlined,
            taller.address ?? 'Dirección no registrada',
          ),
          if (taller.phone != null) ...[
            const SizedBox(height: 6),
            _buildDato(Icons.phone_outlined, taller.phone!),
          ],
          if (taller.description != null) ...[
            const SizedBox(height: 12),
            Text(
              taller.description!,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: Colors.grey.shade800,
              ),
            ),
          ],
          if (_controller.puedeEditar) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _abrirEdicion,
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: _primaryGreen),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: const Text(
                  'Editar perfil',
                  style: TextStyle(
                    color: _primaryGreen,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDato(IconData icono, String texto) {
    return Row(
      children: [
        Icon(icono, color: Colors.grey.shade500, size: 18),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            texto,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
          ),
        ),
      ],
    );
  }

  Widget _buildTituloSeccion(String titulo, {Widget? accion}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            titulo,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: _primaryGreen,
            ),
          ),
          ?accion,
        ],
      ),
    );
  }

  // 3. SERVICIOS (catálogo del taller)
  Widget _buildServicios(List<Prenda> servicios) {
    if (servicios.isEmpty) {
      return _buildVacio('Aún no hay servicios en el catálogo');
    }

    return SizedBox(
      height: 130,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: servicios.length,
        itemBuilder: (context, index) => _buildServiceItem(servicios[index]),
      ),
    );
  }

  Widget _buildServiceItem(Prenda prenda) {
    final imagenUrl = prenda.imagenUrl;

    return Container(
      width: 85,
      margin: const EdgeInsets.only(right: 14),
      child: Column(
        children: [
          Container(
            width: 85,
            height: 90,
            decoration: BoxDecoration(
              color: const Color(0xFFE2E8F0),
              borderRadius: BorderRadius.circular(16),
              image: imagenUrl != null
                  ? DecorationImage(
                      image: NetworkImage(imagenUrl),
                      fit: BoxFit.cover,
                    )
                  : null,
            ),
            child: imagenUrl == null
                ? const Icon(Icons.checkroom, color: _primaryGreen, size: 36)
                : null,
          ),
          const SizedBox(height: 6),
          Text(
            prenda.nombre,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  // 4. FOTOS DEL NEGOCIO / TRABAJOS REALIZADOS
  Widget _buildBotonSubirFoto() {
    if (_controller.subiendoFoto) {
      return const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(strokeWidth: 2, color: _primaryGreen),
      );
    }
    return IconButton(
      tooltip: 'Agregar foto',
      icon: const Icon(Icons.add_a_photo, color: _primaryGreen),
      onPressed: _subirFotoGaleria,
    );
  }

  Widget _buildGaleria(List<String> fotos) {
    if (fotos.isEmpty) return _buildVacio('No hay fotos cargadas aún');

    return SizedBox(
      height: 120,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: fotos.length,
        itemBuilder: (context, index) {
          return Container(
            width: 120,
            margin: const EdgeInsets.only(right: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFE2E8F0),
              borderRadius: BorderRadius.circular(16),
              image: DecorationImage(
                image: NetworkImage(fotos[index]),
                fit: BoxFit.cover,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildVacio(String mensaje) {
    return SizedBox(
      height: 80,
      child: Center(
        child: Text(mensaje, style: TextStyle(color: Colors.grey.shade500)),
      ),
    );
  }
}
