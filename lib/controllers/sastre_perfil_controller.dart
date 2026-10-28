import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_error.dart';
import '../core/imagenes.dart';
import '../models/pedido.dart';
import '../models/prenda.dart';
import '../models/taller.dart';
import '../models/usuario.dart';
import '../services/auth_service.dart';
import '../services/catalogo_service.dart';
import '../services/pedido_service.dart';
import '../services/perfil_service.dart';
import '../services/taller_service.dart';

/// Estado y acciones del perfil del sastre (o recepcionista): su perfil
/// y fotos personales, el taller donde trabaja, el catálogo de trabajos
/// y un resumen de los pedidos.
///
/// Las acciones devuelven null si salieron bien o el mensaje de error.
class SastrePerfilController extends ChangeNotifier {
  SastrePerfilController({
    required this.tallerId,
    required this.rol,
    PerfilService? perfilService,
    TallerService? tallerService,
    CatalogoService? catalogoService,
    PedidoService? pedidoService,
    AuthService? authService,
  })  : _perfilService = perfilService ?? PerfilService(),
        _tallerService = tallerService ?? TallerService(),
        _catalogoService = catalogoService ?? CatalogoService(),
        _pedidoService = pedidoService ?? PedidoService(),
        _authService = authService ?? AuthService();

  final String tallerId;
  final AppRole rol;
  final PerfilService _perfilService;
  final TallerService _tallerService;
  final CatalogoService _catalogoService;
  final PedidoService _pedidoService;
  final AuthService _authService;

  Usuario? perfil;
  Taller? taller;

  /// Trabajos del catálogo del taller, los más recientes primero.
  List<Prenda> catalogo = [];
  List<Pedido> _pedidos = [];

  bool cargando = false;
  bool guardando = false;
  bool subiendoAvatar = false;
  bool subiendoPortada = false;
  String? errorCarga;

  bool _disposed = false;

  int contar(EstadoPedido estado) =>
      _pedidos.where((p) => p.estado == estado).length;

  int get pedidosActivos => _pedidos.where((p) => p.activo).length;

  /// El sastre (y el admin) agregan trabajos; recepción solo los ve.
  bool get puedeAgregarTrabajos =>
      rol == AppRole.tailor || rol == AppRole.admin;

  /// Cada sastre edita los trabajos que subió; el admin, todos.
  bool puedeEditar(Prenda trabajo) =>
      rol == AppRole.admin ||
      (rol == AppRole.tailor && trabajo.creadoPor == perfil?.id);

  Future<void> cargar() async {
    cargando = true;
    errorCarga = null;
    _notificar();
    try {
      final resultados = await Future.wait([
        _perfilService.obtenerMiPerfil(),
        _tallerService.obtenerTaller(tallerId),
        _catalogoService.obtenerCatalogo(tallerId),
        _pedidoService.obtenerPedidos(tallerId),
      ]);
      perfil = resultados[0] as Usuario;
      taller = resultados[1] as Taller;
      catalogo = resultados[2] as List<Prenda>;
      _pedidos = resultados[3] as List<Pedido>;
    } catch (e) {
      errorCarga = mensajeDeError(e);
    } finally {
      cargando = false;
      _notificar();
    }
  }

  Future<String?> guardarPerfil({
    required String fullName,
    String? phone,
    String? city,
  }) =>
      _ejecutar(() async {
        perfil = await _perfilService.actualizarMiPerfil(
          fullName: fullName,
          phone: phone,
          city: city,
        );
      });

  /// Sube la foto de perfil o de portada.
  Future<String?> cambiarFoto(FotoPerfil tipo, XFile imagen) async {
    _marcarSubida(tipo, true);
    try {
      perfil = await _perfilService.cambiarFoto(
        tipo,
        await imagen.readAsBytes(),
        extensionDe(imagen.name.isNotEmpty ? imagen.name : imagen.path),
      );
      return null;
    } catch (e) {
      return mensajeDeError(e);
    } finally {
      _marcarSubida(tipo, false);
    }
  }

  /// Crea un trabajo nuevo ([existente] null) o edita uno. [imagen] es la
  /// foto nueva elegida, si la hay; si no, se conserva la anterior.
  Future<String?> guardarTrabajo({
    Prenda? existente,
    required String nombre,
    String? tipo,
    String? descripcion,
    double precioBase = 0,
    XFile? imagen,
  }) =>
      _ejecutar(() async {
        var imagenUrl = existente?.imagenUrl;
        if (imagen != null) {
          imagenUrl = await _catalogoService.subirImagen(
            tallerId,
            await imagen.readAsBytes(),
            extensionDe(imagen.name.isNotEmpty ? imagen.name : imagen.path),
          );
        }

        if (existente == null) {
          final nuevo = await _catalogoService.crear(
            tallerId: tallerId,
            nombre: nombre,
            tipo: tipo,
            descripcion: descripcion,
            precioBase: precioBase,
            imagenUrl: imagenUrl,
          );
          catalogo = [nuevo, ...catalogo];
        } else {
          final editado = await _catalogoService.actualizar(
            existente.id,
            nombre: nombre,
            tipo: tipo,
            descripcion: descripcion,
            precioBase: precioBase,
            imagenUrl: imagenUrl,
          );
          catalogo = [
            for (final t in catalogo) t.id == editado.id ? editado : t,
          ];
        }
      });

  Future<String?> eliminarTrabajo(Prenda trabajo) => _ejecutar(() async {
        await _catalogoService.eliminar(trabajo.id);
        catalogo = catalogo.where((t) => t.id != trabajo.id).toList();
      });

  Future<String?> cambiarContrasena(String nueva) =>
      _ejecutar(() => _perfilService.cambiarContrasena(nueva));

  Future<void> cerrarSesion() => _authService.signOut();

  void _marcarSubida(FotoPerfil tipo, bool valor) {
    if (tipo == FotoPerfil.avatar) {
      subiendoAvatar = valor;
    } else {
      subiendoPortada = valor;
    }
    _notificar();
  }

  Future<String?> _ejecutar(Future<void> Function() accion) async {
    guardando = true;
    _notificar();
    try {
      await accion();
      return null;
    } catch (e) {
      return mensajeDeError(e);
    } finally {
      guardando = false;
      _notificar();
    }
  }

  void _notificar() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
