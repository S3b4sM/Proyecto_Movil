import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Reglas de la sesión: no queda abierta cuando la persona sale de la app.
///
/// * La sesión solo vive en memoria ([SesionEnMemoria]): si la app se
///   cierra (desde recientes, al reiniciar el teléfono o porque Android la
///   cierra), al abrirla otra vez pide iniciar sesión.
/// * Salir con el botón atrás desde el Inicio cierra la sesión
///   ([salirDeLaApp]). En Android 12+ ese botón no cierra la app, solo la
///   manda a segundo plano, así que la sesión se cierra a mano.
/// * Si la app pasa más de [limiteSegundoPlano] en segundo plano (botón
///   Inicio o cambiar de app), al volver pide iniciar sesión
///   ([VigilanteSesion]). Elegir una foto o usar la cámara no la cierra si
///   se vuelve antes.
const Duration limiteSegundoPlano = Duration(minutes: 5);

/// Navegador de la app, para volver al login desde cualquier pantalla.
final GlobalKey<NavigatorState> navegadorApp = GlobalKey<NavigatorState>();

/// Clave con la que supabase_flutter guardaba la sesión para el proyecto:
/// `sb-<proyecto>-auth-token`.
String claveSesionPara(String url) =>
    'sb-${Uri.parse(url).host.split('.').first}-auth-token';

/// Sesión de Supabase guardada solo en memoria: nunca se escribe en el
/// teléfono. Al iniciar borra la sesión que guardaban las versiones
/// anteriores de la app (SharedPreferences).
class SesionEnMemoria extends LocalStorage {
  SesionEnMemoria({required this.claveSesion, LocalStorage? anterior})
      : _anterior = anterior ?? SharedPreferencesLocalStorage(persistSessionKey: claveSesion);

  final String claveSesion;

  /// Donde supabase_flutter guardaba la sesión por defecto.
  final LocalStorage _anterior;

  String? _sesion;

  @override
  Future<void> initialize() async {
    try {
      await _anterior.initialize();
      await _anterior.removePersistedSession();
    } catch (e) {
      debugPrint('No se pudo borrar la sesión guardada anterior: $e');
    }
  }

  @override
  Future<bool> hasAccessToken() async => _sesion != null;

  @override
  Future<String?> accessToken() async => _sesion;

  @override
  Future<void> persistSession(String persistSessionString) async =>
      _sesion = persistSessionString;

  @override
  Future<void> removePersistedSession() async => _sesion = null;
}

/// Cierra la sesión en este teléfono y vuelve al login, quitando las
/// pantallas que hubiera abiertas. Supabase borra la sesión local antes de
/// avisar al servidor, así que también funciona sin internet.
Future<void> cerrarSesionLocal({SupabaseClient? cliente}) async {
  final auth = (cliente ?? Supabase.instance.client).auth;
  if (auth.currentSession == null) return;
  try {
    await auth.signOut();
  } catch (e) {
    // La sesión local ya se borró; solo falló avisar al servidor
    debugPrint('Cierre de sesión sin confirmar en el servidor: $e');
  }
  navegadorApp.currentState?.pushNamedAndRemoveUntil('/login', (_) => false);
}

/// Botón atrás en el Inicio de cualquier rol: cierra la sesión y sale.
Future<void> salirDeLaApp() async {
  await cerrarSesionLocal();
  await SystemNavigator.pop();
}

/// Cierra la sesión si la app estuvo en segundo plano más de [limite].
class VigilanteSesion with WidgetsBindingObserver {
  VigilanteSesion({
    this.limite = limiteSegundoPlano,
    DateTime Function()? reloj,
    Future<void> Function()? alVencer,
  })  : _reloj = reloj ?? DateTime.now,
        _alVencer = alVencer ?? cerrarSesionLocal;

  final Duration limite;
  final DateTime Function() _reloj;
  final Future<void> Function() _alVencer;

  /// Desde cuándo la app está en segundo plano (null si está a la vista).
  DateTime? _desde;

  void iniciar() => WidgetsBinding.instance.addObserver(this);

  void detener() => WidgetsBinding.instance.removeObserver(this);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _desde ??= _reloj();
      case AppLifecycleState.resumed:
        final desde = _desde;
        _desde = null;
        if (desde != null && _reloj().difference(desde) >= limite) {
          _alVencer();
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }
}
