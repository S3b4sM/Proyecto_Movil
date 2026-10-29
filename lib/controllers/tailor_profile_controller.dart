import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import '../core/app_error.dart';
import '../core/imagenes.dart';
import '../models/prenda.dart';
import '../models/servicio_taller.dart';
import '../models/taller.dart';
import '../models/usuario.dart';
import '../services/auth_service.dart';
import '../services/catalogo_service.dart';
import '../services/servicios_taller_service.dart';
import '../services/taller_service.dart';

/// Estado y acciones de la pantalla "Mi Negocio" del taller.
///
/// La vista solo escucha este controlador y muestra su estado. Las
/// acciones puntuales devuelven null si salieron bien o el mensaje de
/// error para mostrarlo al usuario.
class TailorProfileController extends ChangeNotifier {
  TailorProfileController({
    required this.tallerId,
    TallerService? tallerService,
    ServiciosTallerService? serviciosService,
    CatalogoService? catalogoService,
    AuthService? authService,
  })  : _tallerService = tallerService ?? TallerService(),
        _serviciosServiceInyectado = serviciosService,
        _catalogoServiceInyectado = catalogoService,
        _authService = authService ?? AuthService();

  final String tallerId;
  final TallerService _tallerService;
  final ServiciosTallerService? _serviciosServiceInyectado;
  final CatalogoService? _catalogoServiceInyectado;
  final AuthService _authService;

  // Se crean al usarse, para que las pruebas no necesiten Supabase
  ServiciosTallerService get _serviciosService =>
      _serviciosServiceInyectado ?? (_serviciosCreado ??= ServiciosTallerService());
  CatalogoService get _catalogoService =>
      _catalogoServiceInyectado ?? (_catalogoCreado ??= CatalogoService());
  ServiciosTallerService? _serviciosCreado;
  CatalogoService? _catalogoCreado;

  Taller? taller;

  /// Lo que ofrece el taller (tabla servicios_taller).
  List<ServicioTaller> servicios = [];

  /// Trabajos ya realizados, con foto y descripción (catalogo_prendas).
  List<Prenda> catalogo = [];
  AppRole? rol;

  bool cargando = false;
  bool subiendoFoto = false;
  bool subiendoBanner = false;
  bool subiendoLogo = false;
  bool guardando = false;

  /// Error al cargar la pantalla (se muestra en lugar del contenido).
  String? errorCarga;

  bool _disposed = false;

  /// Cualquier miembro del taller (admin, sastre o recepción) lo edita.
  bool get puedeEditar => rol != null && rol != AppRole.client;

  /// Fotos de la galería, la más reciente primero.
  List<String> get galeria => taller?.galeria.reversed.toList() ?? const [];

  /// Pasos para completar el perfil del negocio: (hecho, qué falta)
  List<(bool, String)> get pasosPerfil {
    final t = taller;
    return [
      (t?.logoUrl != null, 'Sube el logo del taller'),
      (t?.bannerUrl != null, 'Agrega una foto de portada'),
      ((t?.description ?? '').trim().isNotEmpty, 'Escribe una descripción'),
      (t?.horario.configurado ?? false, 'Configura el horario de atención'),
      (servicios.isNotEmpty, 'Agrega los servicios que ofreces'),
      (catalogo.isNotEmpty, 'Sube trabajos a tu catálogo'),
      (galeria.isNotEmpty, 'Agrega fotos del negocio'),
    ];
  }

  /// Avance del perfil entre 0 y 1.
  double get avancePerfil {
    final pasos = pasosPerfil;
    return pasos.where((p) => p.$1).length / pasos.length;
  }

  /// Recarga todo. Con [silencioso] no muestra la carga en pantalla
  /// (para las actualizaciones en tiempo real).
  Future<void> cargar({bool silencioso = false}) async {
    if (!silencioso) cargando = true;
    errorCarga = null;
    _notificar();

    try {
      final resultados = await Future.wait([
        _tallerService.obtenerTaller(tallerId),
        _tallerService.obtenerCatalogo(tallerId),
        _tallerService.obtenerMiRol(tallerId),
        _cargarServicios(),
      ]);
      taller = resultados[0] as Taller;
      catalogo = resultados[1] as List<Prenda>;
      rol = resultados[2] as AppRole?;
      servicios = resultados[3] as List<ServicioTaller>;
    } catch (e) {
      errorCarga = mensajeDeError(e);
    } finally {
      cargando = false;
      _notificar();
    }
  }

  // Si la tabla de servicios aún no existe, el resto de la pantalla carga
  Future<List<ServicioTaller>> _cargarServicios() async {
    try {
      return await _serviciosService.obtener(tallerId);
    } catch (e) {
      debugPrint('No se pudieron cargar los servicios: $e');
      return servicios;
    }
  }

  // ==========================================
  // FOTOS DEL TALLER
  // ==========================================

  Future<String?> agregarFoto(XFile imagen) async {
    subiendoFoto = true;
    _notificar();
    try {
      final url = await _tallerService.agregarFotoGaleria(
        tallerId,
        await imagen.readAsBytes(),
        extensionDe(imagen.name),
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

  Future<String?> quitarFoto(String url) => _ejecutar(() async {
        await _tallerService.quitarFotoGaleria(tallerId, url);
        final actual = taller;
        if (actual != null) {
          taller = actual.copyWith(
            galeria: actual.galeria.where((f) => f != url).toList(),
          );
        }
      });

  Future<String?> cambiarBanner(XFile imagen) async {
    subiendoBanner = true;
    _notificar();
    try {
      taller = await _tallerService.cambiarBanner(
        tallerId,
        await imagen.readAsBytes(),
        extensionDe(imagen.name),
        anterior: taller?.bannerUrl,
      );
      return null;
    } catch (e) {
      return mensajeDeError(e);
    } finally {
      subiendoBanner = false;
      _notificar();
    }
  }

  Future<String?> quitarBanner() => _ejecutar(() async {
        taller = await _tallerService.quitarBanner(taller!);
      });

  Future<String?> cambiarLogo(XFile imagen) async {
    subiendoLogo = true;
    _notificar();
    try {
      taller = await _tallerService.cambiarLogo(
        taller!,
        await imagen.readAsBytes(),
        extensionDe(imagen.name),
      );
      return null;
    } catch (e) {
      return mensajeDeError(e);
    } finally {
      subiendoLogo = false;
      _notificar();
    }
  }

  Future<String?> quitarLogo() => _ejecutar(() async {
        taller = await _tallerService.quitarLogo(taller!);
      });

  // ==========================================
  // DATOS Y HORARIO
  // ==========================================

  Future<String?> guardarDatos({
    required String name,
    String? specialty,
    String? description,
    String? address,
    String? phone,
    int yearsExperience = 0,
  }) =>
      _ejecutar(() async {
        taller = await _tallerService.actualizarDatos(
          tallerId,
          name: name,
          specialty: specialty,
          description: description,
          address: address,
          phone: phone,
          yearsExperience: yearsExperience,
        );
      });

  Future<String?> guardarHorario(HorarioTaller horario) => _ejecutar(() async {
        taller = await _tallerService.guardarHorario(tallerId, horario);
      });

  // ==========================================
  // SERVICIOS
  // ==========================================

  Future<String?> guardarServicio({
    ServicioTaller? existente,
    required String nombre,
    String? descripcion,
    double? precioDesde,
    String? duracion,
  }) =>
      _ejecutar(() async {
        final guardado = await _serviciosService.guardar(
          tallerId: tallerId,
          id: existente?.id,
          nombre: nombre,
          descripcion: descripcion,
          precioDesde: precioDesde,
          duracion: duracion,
        );
        servicios = existente == null
            ? [...servicios, guardado]
            : [for (final s in servicios) s.id == guardado.id ? guardado : s];
      });

  Future<String?> eliminarServicio(ServicioTaller servicio) => _ejecutar(() async {
        await _serviciosService.eliminar(servicio.id);
        servicios = servicios.where((s) => s.id != servicio.id).toList();
      });

  // ==========================================
  // CATÁLOGO DE TRABAJOS
  // ==========================================

  /// Crea o edita un trabajo. Si llega [imagen] se sube y reemplaza la foto.
  Future<String?> guardarTrabajo({
    Prenda? existente,
    required String nombre,
    String? descripcion,
    XFile? imagen,
  }) =>
      _ejecutar(() async {
        var url = existente?.imagenUrl;
        if (imagen != null) {
          url = await _catalogoService.subirImagen(
            tallerId,
            await imagen.readAsBytes(),
            extensionDe(imagen.name),
          );
        }
        final guardado = existente == null
            ? await _catalogoService.crear(
                tallerId: tallerId,
                nombre: nombre,
                descripcion: descripcion,
                imagenUrl: url,
              )
            : await _catalogoService.actualizar(
                existente.id,
                nombre: nombre,
                tipo: existente.tipo,
                descripcion: descripcion,
                precioBase: existente.precioBase,
                imagenUrl: url,
              );
        // La foto reemplazada ya no se usa
        if (imagen != null && existente?.imagenUrl != null) {
          await _tallerService.borrarArchivo(existente!.imagenUrl);
        }
        catalogo = existente == null
            ? [guardado, ...catalogo]
            : [for (final p in catalogo) p.id == guardado.id ? guardado : p];
      });

  Future<String?> eliminarTrabajo(Prenda trabajo) => _ejecutar(() async {
        await _catalogoService.eliminar(trabajo.id);
        await _tallerService.borrarArchivo(trabajo.imagenUrl);
        catalogo = catalogo.where((p) => p.id != trabajo.id).toList();
      });

  Future<void> cerrarSesion() => _authService.signOut();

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
