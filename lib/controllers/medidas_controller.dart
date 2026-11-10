import 'package:flutter/foundation.dart';
import '../core/app_error.dart';
import '../core/catalogo_medidas.dart';
import '../models/cliente.dart';
import '../models/ficha_medidas.dart';
import '../models/historial_medida.dart';
import '../services/auth_service.dart';
import '../services/medidas_service.dart';

/// Quién hizo la última edición de una ficha, visto desde quien mira.
enum EditorFicha { yo, cliente, taller }

/// Fichas de medidas de una persona, para dos usos:
/// * [MedidasController.miCuenta]: el cliente gestiona "Mis medidas".
/// * [MedidasController.deCliente]: el taller ve y edita las medidas de
///   uno de sus clientes, y le agrega fichas si no tiene.
///
/// Las acciones devuelven null si salieron bien o el mensaje de error.
class MedidasController extends ChangeNotifier {
  MedidasController.miCuenta({
    MedidasService? medidasService,
    AuthService? authService,
  })  : cliente = null,
        _medidasService = medidasService ?? MedidasService(),
        _authService = authService ?? AuthService();

  MedidasController.deCliente(
    Cliente this.cliente, {
    MedidasService? medidasService,
    AuthService? authService,
  })  : _medidasService = medidasService ?? MedidasService(),
        _authService = authService ?? AuthService();

  /// null cuando son las medidas de la propia cuenta.
  final Cliente? cliente;
  final MedidasService _medidasService;
  final AuthService _authService;

  List<FichaMedidas> fichas = [];

  /// Valores anteriores de las medidas de cada ficha (id -> registros).
  Map<String, List<RegistroMedida>> historial = {};
  bool cargando = false;
  bool guardando = false;
  String? errorCarga;

  bool _disposed = false;

  bool get esVistaTaller => cliente != null;
  String? get _miId => _authService.currentUser?.id;

  Future<void> cargar() async {
    cargando = true;
    errorCarga = null;
    _notificar();
    try {
      fichas = esVistaTaller
          ? await _medidasService.fichasDe(cliente!)
          : await _medidasService.misFichas();
      await _cargarHistorial();
    } catch (e) {
      errorCarga = mensajeDeError(e);
    } finally {
      cargando = false;
      _notificar();
    }
  }

  /// Sin la migración del historial, simplemente no se muestran cambios.
  Future<void> _cargarHistorial() async {
    try {
      final registros = await _medidasService.historial([for (final f in fichas) f.id]);
      historial = {};
      for (final r in registros) {
        historial.putIfAbsent(r.fichaId, () => []).add(r);
      }
    } catch (_) {
      historial = {};
    }
  }

  /// Últimos cambios de las medidas de una ficha.
  List<CambioMedida> cambios(FichaMedidas ficha) =>
      CambioMedida.recientes(historial[ficha.id] ?? const []);

  /// Crea ([existente] null) o actualiza una ficha. Solo se guardan las
  /// medidas con valor; ninguna es obligatoria. [camara] marca las medidas
  /// que se tomaron con la cámara.
  Future<String?> guardar({
    FichaMedidas? existente,
    required String nombre,
    required String genero,
    required Map<String, String> datos,
    Map<String, SelloCamara> camara = const {},
    String? notas,
  }) =>
      _ejecutar(() async {
        final limpios = limpiarMedidas(datos);
        final error = erroresDeMedidas(limpios).entries.firstOrNull;
        if (error != null) {
          throw Exception('${MeasuresCatalog.etiqueta(error.key) ?? error.key}: ${error.value}');
        }
        final sellos = {
          for (final MapEntry(:key, :value) in camara.entries)
            if (limpios.containsKey(key)) key: value,
        };
        if (existente != null) {
          final editada = await _medidasService.actualizar(
            existente.id,
            nombre: nombre,
            genero: genero,
            datos: limpios,
            camara: sellos.isEmpty && existente.camara.isEmpty ? null : sellos,
            notas: notas,
          );
          fichas = [for (final f in fichas) f.id == editada.id ? editada : f];
          await _cargarHistorial();
          return;
        }

        // Dónde vive la ficha nueva: en la cuenta del cliente si la tiene
        // (así la ve en "Mis medidas"); si no, en su registro del taller.
        final perfilDestino = esVistaTaller ? cliente!.perfilId : _miId;
        final nueva = await _medidasService.crear(
          perfilId: perfilDestino,
          clienteId: perfilDestino == null ? cliente?.id : null,
          nombre: nombre,
          genero: genero,
          datos: limpios,
          camara: sellos,
          notas: notas,
        );
        fichas = [nueva, ...fichas];
        await _cargarHistorial();
      });

  Future<String?> eliminar(FichaMedidas ficha) => _ejecutar(() async {
        await _medidasService.eliminar(ficha.id);
        fichas = fichas.where((f) => f.id != ficha.id).toList();
      });

  /// El cliente borra las fichas de su cuenta; el taller, las que viven
  /// en su registro (no las de la cuenta del cliente).
  bool puedeEliminar(FichaMedidas ficha) => esVistaTaller
      ? ficha.clienteId != null
      : ficha.perfilId != null && ficha.perfilId == _miId;

  EditorFicha editor(FichaMedidas ficha) {
    final autor = ficha.actualizadoPor;
    if (autor == null || autor == _miId) return EditorFicha.yo;
    if (esVistaTaller) {
      return autor == cliente!.perfilId ? EditorFicha.cliente : EditorFicha.taller;
    }
    return EditorFicha.taller;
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

/// Deja solo las medidas con valor, con punto decimal: {"pecho": "98.5"}.
Map<String, String> limpiarMedidas(Map<String, String> datos) {
  final limpios = <String, String>{};
  datos.forEach((clave, valor) {
    final v = valor.trim().replaceAll(',', '.');
    if (v.isNotEmpty) limpios[clave] = v;
  });
  return limpios;
}

/// Valida un valor de medida en cm, o en metros si [unidad] es 'm'
/// (la estatura). Con [clave] se usa el rango de esa medida del catálogo.
/// Vacío es válido (no es obligatorio).
String? validarMedida(String? valor, {String unidad = 'cm', String? clave}) {
  final t = valor?.trim().replaceAll(',', '.') ?? '';
  if (t.isEmpty) return null;
  if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(t)) return 'Escribe solo el número, ej: ${unidad == 'm' ? '1.65' : '92.5'}';
  final n = double.parse(t);
  final decimales = t.contains('.') ? t.split('.').last.length : 0;

  if (unidad == 'm') {
    if (n >= 50 && n <= 250) return 'Escríbela en metros: ${_texto(n / 100)}';
    if (decimales > 2) return 'Máximo dos decimales';
  } else if (decimales > 1) {
    return 'Máximo un decimal, ej: 92.5';
  }
  final (minimo, maximo) = clave == null
      ? (unidad == 'm' ? (0.5, 2.5) : (1.0, 260.0))
      : MeasuresCatalog.rango(clave);
  if (n < minimo || n > maximo) return 'Entre ${_texto(minimo)} y ${_texto(maximo)} $unidad';
  return null;
}

/// Revisa que una medida sea coherente con las demás de la ficha
/// ([valores]: clave -> texto). Devuelve el error o null.
String? validarCoherencia(String clave, Map<String, String> valores) {
  double? v(String c) => double.tryParse((valores[c] ?? '').trim().replaceAll(',', '.'));
  final propio = v(clave);
  if (propio == null) return null;
  // (medida, debe ser menor que, mensaje)
  const reglas = [
    ('bajo_busto', 'busto', 'Debe ser menor que el busto'),
    ('entrepierna', 'largo_pantalon', 'Debe ser menor que el largo del pantalón'),
    ('tiro', 'largo_pantalon', 'Debe ser menor que el largo del pantalón'),
    ('largo_hombro', 'hombros', 'Debe ser menor que el ancho de hombros'),
    ('altura_busto', 'talle_delantero', 'Debe ser menor que el talle delantero'),
  ];
  for (final (menor, mayor, mensaje) in reglas) {
    if (clave == menor) {
      final otro = v(mayor);
      if (otro != null && propio >= otro) return mensaje;
    }
  }
  // Una cintura mucho mayor que la cadera suele ser un error de digitación
  if (clave == 'cintura') {
    final cadera = v('cadera');
    if (cadera != null && propio > cadera * 1.6) return 'Revisa: es mucho mayor que la cadera';
  }
  return null;
}

/// Número sin ".0" al final: 2.0 -> "2", 1.5 -> "1.5".
String _texto(double n) => n == n.roundToDouble() ? n.toInt().toString() : n.toString();

/// Errores de una ficha ya limpia (clave -> mensaje): rango de cada medida
/// y coherencia entre ellas. Vacío si todo está bien.
Map<String, String> erroresDeMedidas(Map<String, String> datos) {
  final errores = <String, String>{};
  for (final MapEntry(key: clave, value: valor) in datos.entries) {
    final error = validarMedida(valor, unidad: MeasuresCatalog.unidad(clave), clave: clave) ??
        validarCoherencia(clave, datos);
    if (error != null) errores[clave] = error;
  }
  return errores;
}
