import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_error.dart';
import '../models/prenda.dart';
import '../models/taller.dart';
import '../models/usuario.dart';
import '../services/auth_service.dart';
import '../services/taller_service.dart';

/// Estado y acciones de la pantalla "Mi Negocio" del sastre.
///
/// La vista solo escucha este controlador y muestra su estado. Las
/// acciones puntuales devuelven null si salieron bien o el mensaje de
/// error para mostrarlo al usuario.
class TailorProfileController extends ChangeNotifier {
  TailorProfileController({
    required this.tallerId,
    TallerService? tallerService,
    AuthService? authService,
  })  : _tallerService = tallerService ?? TallerService(),
        _authService = authService ?? AuthService();

  final String tallerId;
  final TallerService _tallerService;
  final AuthService _authService;

  Taller? taller;
  List<Prenda> servicios = [];
  AppRole? rol;

  bool cargando = false;
  bool subiendoFoto = false;
  bool subiendoBanner = false;
  bool guardando = false;

  /// Error al cargar la pantalla (se muestra en lugar del contenido).
  String? errorCarga;

  bool _disposed = false;

  /// Solo el administrador puede editar el perfil y las imágenes.
  bool get puedeEditar => rol == AppRole.admin;

  /// Fotos de la galería, la más reciente primero.
  List<String> get galeria => taller?.galeria.reversed.toList() ?? const [];

  Future<void> cargar() async {
    cargando = true;
    errorCarga = null;
    _notificar();

    try {
      final resultados = await Future.wait([
        _tallerService.obtenerTaller(tallerId),
        _tallerService.obtenerCatalogo(tallerId),
        _tallerService.obtenerMiRol(tallerId),
      ]);
      taller = resultados[0] as Taller;
      servicios = resultados[1] as List<Prenda>;
      rol = resultados[2] as AppRole?;
    } catch (e) {
      errorCarga = mensajeDeError(e);
    } finally {
      cargando = false;
      _notificar();
    }
  }

  Future<String?> agregarFoto(XFile imagen) async {
    subiendoFoto = true;
    _notificar();
    try {
      final url = await _tallerService.agregarFotoGaleria(
        tallerId,
        await imagen.readAsBytes(),
        _extension(imagen),
      );
      final actual = taller;
      if (actual != null) {
        taller = actual.copyWith(galeria: [...actual.galeria, url]);
      }
      return null;
    } catch (e) {
      return mensajeDeError(e);
    } finally {
      subiendoFoto = false;
      _notificar();
    }
  }

  Future<String?> cambiarBanner(XFile imagen) async {
    subiendoBanner = true;
    _notificar();
    try {
      taller = await _tallerService.cambiarBanner(
        tallerId,
        await imagen.readAsBytes(),
        _extension(imagen),
      );
      return null;
    } catch (e) {
      return mensajeDeError(e);
    } finally {
      subiendoBanner = false;
      _notificar();
    }
  }

  Future<String?> guardarDatos({
    required String name,
    String? specialty,
    String? description,
    String? address,
    String? phone,
    int yearsExperience = 0,
  }) async {
    guardando = true;
    _notificar();
    try {
      taller = await _tallerService.actualizarDatos(
        tallerId,
        name: name,
        specialty: specialty,
        description: description,
        address: address,
        phone: phone,
        yearsExperience: yearsExperience,
      );
      return null;
    } catch (e) {
      return mensajeDeError(e);
    } finally {
      guardando = false;
      _notificar();
    }
  }

  Future<void> cerrarSesion() => _authService.signOut();

  // XFile.name trae la extensión también en web (path es un blob: allí).
  static String _extension(XFile imagen) {
    final nombre = imagen.name;
    final punto = nombre.lastIndexOf('.');
    return punto == -1 ? 'jpg' : nombre.substring(punto + 1);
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
