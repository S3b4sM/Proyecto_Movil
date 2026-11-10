import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/controllers/medidas_controller.dart';
import 'package:modistapp/controllers/tailor_clientes_controller.dart';
import 'package:modistapp/core/app_error.dart';
import 'package:modistapp/core/catalogo_medidas.dart';
import 'package:modistapp/core/medicion_corporal.dart';
import 'package:modistapp/models/cliente.dart';
import 'package:modistapp/models/ficha_medidas.dart';
import 'package:modistapp/models/historial_medida.dart';
import 'package:modistapp/models/usuario.dart';
import 'package:modistapp/services/auth_service.dart';
import 'package:modistapp/services/cliente_service.dart';
import 'package:modistapp/services/medidas_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _clienteFalso = SupabaseClient('http://localhost', 'test-key');
final _hoy = DateTime(2026, 10, 28);

const _carla = Cliente(
  id: 'c-carla',
  tallerId: 't',
  perfilId: 'u-carla',
  nombreCompleto: 'Carla Ruiz',
);
const _pedro = Cliente(id: 'c-pedro', tallerId: 't', nombreCompleto: 'Pedro Gil');

FichaMedidas _ficha(
  String id, {
  String? perfilId,
  String? clienteId,
  String? editor,
  Map<String, String> datos = const {},
  String genero = MeasuresCatalog.dama,
}) =>
    FichaMedidas(
      id: id,
      perfilId: perfilId,
      clienteId: clienteId,
      nombre: 'Ficha $id',
      genero: genero,
      datos: datos,
      actualizadoPor: editor,
      updatedAt: _hoy,
    );

/// AuthService con un usuario fijo (o ninguno).
class _Auth extends AuthService {
  _Auth(this.id) : super(client: _clienteFalso);
  final String? id;

  @override
  User? get currentUser => id == null
      ? null
      : User(id: id!, appMetadata: const {}, userMetadata: const {}, aud: '', createdAt: '');
}

class _MedidasFalso extends MedidasService {
  _MedidasFalso() : super(client: _clienteFalso);

  List<FichaMedidas> mias = [];
  List<FichaMedidas> deCliente = [];
  Map<String, Object?>? ultimaCreacion;
  Object? error;
  Map<String, SelloCamara>? ultimaEdicionCamara;
  List<RegistroMedida> registros = [];

  @override
  Future<List<FichaMedidas>> misFichas() async => mias;

  @override
  Future<List<FichaMedidas>> fichasDe(Cliente cliente) async => deCliente;

  @override
  Future<Map<String, int>> contarPorCliente(List<Cliente> clientes) async =>
      {'c-carla': 2};

  @override
  Future<FichaMedidas> crear({
    String? perfilId,
    String? clienteId,
    required String nombre,
    required String genero,
    required Map<String, String> datos,
    Map<String, SelloCamara> camara = const {},
    String? notas,
  }) async {
    if (error != null) throw error!;
    ultimaCreacion = {'perfil': perfilId, 'cliente': clienteId, 'datos': datos, 'camara': camara};
    return _ficha('nueva', perfilId: perfilId, clienteId: clienteId, datos: datos, genero: genero);
  }

  @override
  Future<FichaMedidas> actualizar(
    String fichaId, {
    required String nombre,
    required String genero,
    required Map<String, String> datos,
    Map<String, SelloCamara>? camara,
    String? notas,
  }) async {
    ultimaEdicionCamara = camara;
    return _ficha(fichaId, perfilId: 'u-carla', datos: datos, genero: genero, editor: 'u-sastre');
  }

  @override
  Future<List<RegistroMedida>> historial(List<String> fichaIds) async => registros;

  @override
  Future<void> eliminar(String fichaId) async {
    if (error != null) throw error!;
  }
}

class _ClientesFalso extends ClienteService {
  _ClientesFalso() : super(client: _clienteFalso);

  @override
  Future<List<Cliente>> obtenerClientes(String tallerId) async => [_carla, _pedro];
}

void main() {
  group('MedidasController del cliente (Mis medidas)', () {
    test('crea en su propia cuenta y solo guarda lo que llenó', () async {
      final servicio = _MedidasFalso();
      final c = MedidasController.miCuenta(
        medidasService: servicio,
        authService: _Auth('u-carla'),
      );
      await c.cargar();

      final error = await c.guardar(
        nombre: 'Vestido',
        genero: MeasuresCatalog.dama,
        datos: {'busto': ' 90,5 ', 'cintura': '', 'cadera': '98'},
      );
      expect(error, isNull);
      expect(servicio.ultimaCreacion?['perfil'], 'u-carla');
      expect(servicio.ultimaCreacion?['cliente'], isNull);
      expect(servicio.ultimaCreacion?['datos'], {'busto': '90.5', 'cadera': '98'});
      expect(c.fichas.single.id, 'nueva');
    });

    test('borra las suyas, no las que le creó el taller', () {
      final c = MedidasController.miCuenta(
        medidasService: _MedidasFalso(),
        authService: _Auth('u-carla'),
      );
      expect(c.puedeEliminar(_ficha('a', perfilId: 'u-carla')), isTrue);
      expect(c.puedeEliminar(_ficha('b', clienteId: 'c-carla')), isFalse);
    });

    test('ve cuándo el taller ajustó sus medidas', () {
      final c = MedidasController.miCuenta(
        medidasService: _MedidasFalso(),
        authService: _Auth('u-carla'),
      );
      expect(c.editor(_ficha('a', perfilId: 'u-carla', editor: 'u-carla')), EditorFicha.yo);
      expect(c.editor(_ficha('a', perfilId: 'u-carla', editor: 'u-sastre')), EditorFicha.taller);
    });
  });

  group('MedidasController del taller', () {
    test('cliente con cuenta: la ficha nueva va a su cuenta', () async {
      final servicio = _MedidasFalso();
      final c = MedidasController.deCliente(
        _carla,
        medidasService: servicio,
        authService: _Auth('u-sastre'),
      );
      await c.guardar(nombre: 'Traje', genero: MeasuresCatalog.dama, datos: {'busto': '90'});
      expect(servicio.ultimaCreacion?['perfil'], 'u-carla');
      expect(servicio.ultimaCreacion?['cliente'], isNull);
    });

    test('cliente sin cuenta: la ficha va a su registro del taller', () async {
      final servicio = _MedidasFalso();
      final c = MedidasController.deCliente(
        _pedro,
        medidasService: servicio,
        authService: _Auth('u-sastre'),
      );
      await c.guardar(nombre: 'Medidas', genero: MeasuresCatalog.caballero, datos: {'pecho': '100'});
      expect(servicio.ultimaCreacion?['perfil'], isNull);
      expect(servicio.ultimaCreacion?['cliente'], 'c-pedro');
    });

    test('edita las medidas que registró el cliente', () async {
      final servicio = _MedidasFalso()
        ..deCliente = [_ficha('f1', perfilId: 'u-carla', editor: 'u-carla', datos: {'busto': '90'})];
      final c = MedidasController.deCliente(
        _carla,
        medidasService: servicio,
        authService: _Auth('u-sastre'),
      );
      await c.cargar();
      expect(c.editor(c.fichas.single), EditorFicha.cliente);
      expect(c.puedeEliminar(c.fichas.single), isFalse);

      final error = await c.guardar(
        existente: c.fichas.single,
        nombre: 'Ficha f1',
        genero: MeasuresCatalog.dama,
        datos: {'busto': '92'},
      );
      expect(error, isNull);
      expect(c.fichas.single.datos['busto'], '92');
      expect(c.editor(c.fichas.single), EditorFicha.yo);
    });

    test('error al guardar queda legible', () async {
      final servicio = _MedidasFalso()
        ..error = const PostgrestException(message: 'x', code: '42501');
      final c = MedidasController.deCliente(_pedro,
          medidasService: servicio, authService: _Auth('u-sastre'));
      expect(
        await c.guardar(nombre: 'X', genero: MeasuresCatalog.dama, datos: const {}),
        'No tienes permiso para realizar esta acción.',
      );
      expect(c.guardando, isFalse);
    });
  });

  group('Catálogo y validación', () {
    test('ninguna medida es obligatoria y valida rangos', () {
      expect(validarMedida(''), isNull);
      expect(validarMedida(null), isNull);
      expect(validarMedida('98,5'), isNull);
      expect(validarMedida('abc'), 'Escribe solo el número, ej: 92.5');
      expect(validarMedida('9.2.5'), 'Escribe solo el número, ej: 92.5');
      expect(validarMedida('92.55'), 'Máximo un decimal, ej: 92.5');
      expect(validarMedida('0'), 'Entre 1 y 260 cm');
      expect(validarMedida('300'), 'Entre 1 y 260 cm');
    });

    test('cada medida tiene su propio rango', () {
      expect(validarMedida('72', clave: 'cintura'), isNull);
      expect(validarMedida('720', clave: 'cintura'), 'Entre 40 y 200 cm');
      expect(validarMedida('90', clave: 'cuello'), 'Entre 20 y 70 cm');
      expect(validarMedida('15', clave: 'puno'), isNull);
      // Todas las medidas del catálogo tienen un rango con sentido
      for (final m in [
        ...MeasuresCatalog.campos(MeasuresCatalog.dama),
        ...MeasuresCatalog.campos(MeasuresCatalog.caballero),
      ]) {
        final (minimo, maximo) = MeasuresCatalog.rango(m.clave);
        expect(minimo < maximo, isTrue, reason: m.clave);
      }
    });

    test('las medidas deben ser coherentes entre sí', () {
      expect(validarCoherencia('bajo_busto', {'busto': '90', 'bajo_busto': '95'}), 'Debe ser menor que el busto');
      expect(validarCoherencia('bajo_busto', {'busto': '90', 'bajo_busto': '76'}), isNull);
      expect(
        validarCoherencia('entrepierna', {'entrepierna': '110', 'largo_pantalon': '100'}),
        'Debe ser menor que el largo del pantalón',
      );
      expect(validarCoherencia('bajo_busto', {'bajo_busto': '76'}), isNull);
      expect(erroresDeMedidas({'cintura': '720', 'cadera': '98'}).keys, ['cintura']);
      expect(erroresDeMedidas({'cintura': '72', 'cadera': '98', 'estatura': '1.6'}), isEmpty);
    });

    test('la estatura se registra en metros', () {
      expect(MeasuresCatalog.unidad('estatura'), 'm');
      expect(MeasuresCatalog.unidad('cintura'), 'cm');
      expect(validarMedida('1.65', unidad: 'm'), isNull);
      expect(validarMedida('1,7', unidad: 'm'), isNull);
      expect(validarMedida('165', unidad: 'm'), 'Escríbela en metros: 1.65');
      expect(validarMedida('0.3', unidad: 'm'), 'Entre 0.5 y 2.5 m');
      expect(
        MeasuresCatalog.valores({'genero': 'dama', 'estatura': '1.65'}),
        {'Estatura': '1.65 m'},
      );
    });

    test('dama y caballero tienen sus medidas propias y las nuevas', () {
      final dama = MeasuresCatalog.campos(MeasuresCatalog.dama).map((m) => m.clave);
      final caballero =
          MeasuresCatalog.campos(MeasuresCatalog.caballero).map((m) => m.clave);
      expect(dama, containsAll(['busto', 'bajo_busto', 'largo_falda', 'sisa', 'tobillo']));
      expect(caballero, containsAll(['pecho', 'largo_saco', 'largo_chaleco', 'sisa', 'tobillo']));
      expect(dama, isNot(contains('pecho')));
      // Sin claves repetidas dentro de un mismo catálogo
      expect(dama.toSet().length, dama.length);
      expect(caballero.toSet().length, caballero.length);
    });

    test('la ficha cuenta solo las medidas de su género', () {
      final f = _ficha('x', perfilId: 'u', datos: {'busto': '90', 'pecho': '100'});
      expect(f.registradas, 1);
      expect(f.total, MeasuresCatalog.campos(MeasuresCatalog.dama).length);
    });

    test('fromJson descarta valores vacíos', () {
      final f = FichaMedidas.fromJson({
        'id': 'f',
        'perfil_id': 'u',
        'nombre': 'Mis medidas',
        'genero': 'caballero',
        'datos': {'pecho': '100', 'cuello': '', 'cintura': 80},
        'updated_at': '2026-10-28T10:00:00Z',
      });
      expect(f.datos, {'pecho': '100', 'cintura': '80'});
    });
  });

  group('TailorClientesController', () {
    test('filtra por medidas y busca por nombre o teléfono', () async {
      final c = TailorClientesController(
        tallerId: 't',
        rol: AppRole.tailor,
        clienteService: _ClientesFalso(),
        medidasService: _MedidasFalso(),
      );
      await c.cargar();

      expect(c.fichasDe(_carla), 2);
      expect(c.contar(FiltroClientes.conMedidas), 1);
      expect(c.contar(FiltroClientes.sinMedidas), 1);

      c.cambiarFiltro(FiltroClientes.sinMedidas);
      expect(c.visibles.single.nombreCompleto, 'Pedro Gil');

      c.cambiarFiltro(FiltroClientes.todos);
      c.buscar('carla');
      expect(c.visibles.single.id, 'c-carla');
      expect(c.puedeEliminar, isFalse);
    });
  });

  test('si falta una migración el error lo explica en español', () {
    const esperado = 'La base de datos no está actualizada. Pide que ejecuten las '
        'migraciones pendientes de supabase/migrations.';
    expect(
      mensajeDeError(const PostgrestException(
        message: "Could not find the table 'public.fichas_medidas' in the schema cache",
        code: 'PGRST205',
      )),
      esperado,
    );
    expect(mensajeDeError(const PostgrestException(message: 'x', code: '42703')), esperado);
    expect(mensajeDeError(StorageException('Bucket not found', statusCode: '404')), esperado);
  });

  group('Medidas con cámara e historial', () {
    test('guarda el sello de cámara solo de las medidas que quedaron', () async {
      final servicio = _MedidasFalso();
      final c = MedidasController.miCuenta(medidasService: servicio, authService: _Auth('u-carla'));
      final sello = SelloCamara(Confianza.media, _hoy);
      await c.guardar(
        nombre: 'Mis medidas',
        genero: MeasuresCatalog.dama,
        datos: {'cintura': '70', 'cadera': ''},
        camara: {'cintura': sello, 'cadera': sello},
      );
      expect((servicio.ultimaCreacion?['camara'] as Map).keys, ['cintura']);
    });

    test('al editar sin sellos no toca la columna de la cámara', () async {
      final servicio = _MedidasFalso();
      final c = MedidasController.miCuenta(medidasService: servicio, authService: _Auth('u-carla'));
      await c.guardar(
        existente: _ficha('a', perfilId: 'u-carla'),
        nombre: 'Mis medidas',
        genero: MeasuresCatalog.dama,
        datos: {'cintura': '70'},
      );
      expect(servicio.ultimaEdicionCamara, isNull);
    });

    test('muestra cuánto cambió cada medida', () async {
      final servicio = _MedidasFalso()
        ..mias = [_ficha('a', perfilId: 'u-carla', datos: {'cintura': '72'})]
        ..registros = [
          RegistroMedida(fichaId: 'a', clave: 'cintura', valor: '70', fecha: DateTime(2026, 3, 1)),
          RegistroMedida(fichaId: 'a', clave: 'cintura', valor: '72', fecha: DateTime(2026, 5, 1)),
        ];
      final c = MedidasController.miCuenta(medidasService: servicio, authService: _Auth('u-carla'));
      await c.cargar();
      final cambio = c.cambios(c.fichas.single).single;
      expect(cambio.clave, 'cintura');
      expect(cambio.texto, '+2');
      expect(cambio.desde, DateTime(2026, 3, 1));
    });
  });
}
