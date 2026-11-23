import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/core/sesion.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Lo que guardaban las versiones anteriores (SharedPreferences).
class _AlmacenAnterior extends LocalStorage {
  String? guardada = 'sesion guardada';
  bool iniciado = false;

  @override
  Future<void> initialize() async => iniciado = true;
  @override
  Future<bool> hasAccessToken() async => guardada != null;
  @override
  Future<String?> accessToken() async => guardada;
  @override
  Future<void> persistSession(String persistSessionString) async =>
      guardada = persistSessionString;
  @override
  Future<void> removePersistedSession() async => guardada = null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const clave = 'sb-proyecto-auth-token';

  group('SesionEnMemoria', () {
    test('la clave coincide con la que usaba supabase_flutter', () {
      expect(
        claveSesionPara('https://xjnmqopvditzsyrihcyn.supabase.co'),
        'sb-xjnmqopvditzsyrihcyn-auth-token',
      );
    });

    test('borra la sesión que guardaban las versiones anteriores', () async {
      final anterior = _AlmacenAnterior();
      final sesion = SesionEnMemoria(claveSesion: clave, anterior: anterior);
      await sesion.initialize();

      expect(anterior.iniciado, isTrue);
      expect(anterior.guardada, isNull);
      // Al abrir la app no hay sesión: pide iniciar sesión
      expect(await sesion.hasAccessToken(), isFalse);
    });

    test('guarda la sesión solo en memoria, nunca en el teléfono', () async {
      final anterior = _AlmacenAnterior();
      final sesion = SesionEnMemoria(claveSesion: clave, anterior: anterior);
      await sesion.initialize();

      await sesion.persistSession('{"access_token":"t"}');
      expect(await sesion.accessToken(), '{"access_token":"t"}');
      // No se escribe en el almacén del teléfono
      expect(anterior.guardada, isNull);

      await sesion.removePersistedSession();
      expect(await sesion.hasAccessToken(), isFalse);
    });
  });

  group('VigilanteSesion', () {
    late DateTime ahora;
    late int cierres;
    late VigilanteSesion vigilante;

    setUp(() {
      ahora = DateTime(2026, 11, 23, 10);
      cierres = 0;
      vigilante = VigilanteSesion(
        reloj: () => ahora,
        alVencer: () async => cierres++,
      );
    });

    void pasar(Duration tiempo) => ahora = ahora.add(tiempo);

    test('cierra la sesión tras más de 5 minutos en segundo plano', () {
      vigilante.didChangeAppLifecycleState(AppLifecycleState.inactive);
      vigilante.didChangeAppLifecycleState(AppLifecycleState.hidden);
      vigilante.didChangeAppLifecycleState(AppLifecycleState.paused);
      pasar(const Duration(minutes: 6));
      vigilante.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(cierres, 1);
    });

    test('no la cierra si vuelve antes (elegir una foto, la cámara)', () {
      vigilante.didChangeAppLifecycleState(AppLifecycleState.hidden);
      pasar(const Duration(minutes: 4));
      vigilante.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(cierres, 0);

      // El tiempo vuelve a contar desde cero en cada salida
      vigilante.didChangeAppLifecycleState(AppLifecycleState.hidden);
      pasar(const Duration(minutes: 4));
      vigilante.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(cierres, 0);
    });

    test('un aviso o diálogo del sistema (inactive) no cuenta', () {
      vigilante.didChangeAppLifecycleState(AppLifecycleState.inactive);
      pasar(const Duration(minutes: 10));
      vigilante.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(cierres, 0);
    });

    test('cuenta desde que se fue, no desde el último cambio', () {
      vigilante.didChangeAppLifecycleState(AppLifecycleState.hidden);
      pasar(const Duration(minutes: 3));
      vigilante.didChangeAppLifecycleState(AppLifecycleState.paused);
      pasar(const Duration(minutes: 3));
      vigilante.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(cierres, 1);
    });
  });
}
