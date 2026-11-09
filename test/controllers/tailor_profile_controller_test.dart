import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:modistapp/controllers/tailor_profile_controller.dart';
import 'package:modistapp/models/prenda.dart';
import 'package:modistapp/models/servicio_taller.dart';
import 'package:modistapp/models/taller.dart';
import 'package:modistapp/models/usuario.dart';
import 'package:modistapp/services/auth_service.dart';
import 'package:modistapp/services/servicios_taller_service.dart';
import 'package:modistapp/services/taller_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Cliente sin red: los servicios falsos nunca lo usan.
final _clienteFalso = SupabaseClient('http://localhost', 'test-key');

Taller _taller({List<String> galeria = const []}) => Taller(
  id: 't1',
  ownerId: 'u1',
  name: 'Taller Ana',
  galeria: galeria,
  createdAt: DateTime(2026),
);

class _TallerServiceFalso extends TallerService {
  _TallerServiceFalso({this.rol = AppRole.admin, this.fallarCarga = false})
    : super(client: _clienteFalso);

  final AppRole? rol;
  final bool fallarCarga;
  Object? errorAlSubir;
  Map<String, Object?>? ultimosDatos;

  @override
  Future<Taller> obtenerTaller(String tallerId) async {
    if (fallarCarga) {
      throw const PostgrestException(message: 'x', code: 'PGRST116');
    }
    return _taller(galeria: ['vieja.jpg', 'nueva.jpg']);
  }

  @override
  Future<List<Prenda>> obtenerCatalogo(String tallerId) async => [
    const Prenda(id: 'p1', tallerId: 't1', nombre: 'Traje'),
  ];

  @override
  Future<AppRole?> obtenerMiRol(String tallerId) async => rol;

  @override
  Future<String> agregarFotoGaleria(
    String tallerId,
    Uint8List bytes,
    String extension,
  ) async {
    if (errorAlSubir != null) throw errorAlSubir!;
    return 'subida.$extension';
  }

  @override
  Future<Taller> actualizarDatos(
    String tallerId, {
    required String name,
    String? specialty,
    String? description,
    String? address,
    String? phone,
    int yearsExperience = 0,
    double? latitude,
    double? longitude,
  }) async {
    ultimosDatos = {'name': name, 'years': yearsExperience};
    return Taller(
      id: tallerId,
      ownerId: 'u1',
      name: name,
      yearsExperience: yearsExperience,
      createdAt: DateTime(2026),
    );
  }
}

class _ServiciosFalso extends ServiciosTallerService {
  _ServiciosFalso() : super(client: _clienteFalso);

  final List<ServicioTaller> guardados = [
    const ServicioTaller(id: 's1', tallerId: 't1', nombre: 'Arreglos'),
  ];

  @override
  Future<List<ServicioTaller>> obtener(String tallerId) async => guardados;

  @override
  Future<ServicioTaller> guardar({
    required String tallerId,
    String? id,
    required String nombre,
    String? descripcion,
    double? precioDesde,
    String? duracion,
  }) async => ServicioTaller(
    id: id ?? 's${guardados.length + 1}',
    tallerId: tallerId,
    nombre: nombre,
    precioDesde: precioDesde,
  );

  @override
  Future<void> eliminar(String id) async {}
}

TailorProfileController _crear(_TallerServiceFalso service) =>
    TailorProfileController(
      tallerId: 't1',
      tallerService: service,
      serviciosService: _ServiciosFalso(),
      authService: AuthService(client: _clienteFalso),
    );

void main() {
  test('cargar trae taller, servicios, catálogo y rol', () async {
    final c = _crear(_TallerServiceFalso());
    await c.cargar();

    expect(c.taller?.name, 'Taller Ana');
    expect(c.servicios.single.nombre, 'Arreglos');
    expect(c.catalogo.single.nombre, 'Traje');
    expect(c.puedeEditar, isTrue);
    expect(c.errorCarga, isNull);
    expect(c.cargando, isFalse);
  });

  test('la galería muestra primero la foto más reciente', () async {
    final c = _crear(_TallerServiceFalso());
    await c.cargar();
    expect(c.galeria, ['nueva.jpg', 'vieja.jpg']);
  });

  test('cualquier miembro del taller puede editar', () async {
    for (final rol in [AppRole.admin, AppRole.tailor, AppRole.receptionist]) {
      final c = _crear(_TallerServiceFalso(rol: rol));
      await c.cargar();
      expect(c.puedeEditar, isTrue, reason: rol.name);
    }
    final ajeno = _crear(_TallerServiceFalso(rol: null));
    await ajeno.cargar();
    expect(ajeno.puedeEditar, isFalse);
  });

  test('agregar, editar y eliminar servicios actualiza la lista', () async {
    final c = _crear(_TallerServiceFalso());
    await c.cargar();

    expect(
      await c.guardarServicio(nombre: 'Trajes', precioDesde: 350000),
      isNull,
    );
    expect(c.servicios.map((s) => s.nombre), ['Arreglos', 'Trajes']);

    await c.guardarServicio(
      existente: c.servicios.first,
      nombre: 'Arreglos rápidos',
    );
    expect(c.servicios.first.nombre, 'Arreglos rápidos');

    await c.eliminarServicio(c.servicios.last);
    expect(c.servicios.map((s) => s.nombre), ['Arreglos rápidos']);
  });

  test('avance del perfil cuenta lo que ya está completo', () async {
    final c = _crear(_TallerServiceFalso());
    await c.cargar();
    // Tiene servicios, catálogo y galería; le falta lo demás
    expect(c.avancePerfil, closeTo(3 / 7, 0.001));
    expect(
      c.pasosPerfil.firstWhere((p) => !p.$1).$2,
      'Sube el logo del taller',
    );
  });

  test('el horario sabe si el taller está abierto', () {
    final horario = HorarioTaller.fromJson({
      'lun': {'abre': '08:00', 'cierra': '18:00'},
      'dom': null,
    });
    expect(horario.abiertoEn(DateTime(2026, 10, 26, 9)), isTrue); // lunes
    expect(horario.abiertoEn(DateTime(2026, 10, 26, 18)), isFalse);
    expect(horario.abiertoEn(DateTime(2026, 11, 1, 10)), isFalse); // domingo
    expect(HorarioTaller.fromJson(horario.toJson()).franjas.keys, ['lun']);
  });

  test('un error al cargar queda como mensaje legible', () async {
    final c = _crear(_TallerServiceFalso(fallarCarga: true));
    await c.cargar();

    expect(c.taller, isNull);
    expect(c.errorCarga, 'No se encontró la información solicitada.');
  });

  test('agregar foto la añade a la galería', () async {
    final c = _crear(_TallerServiceFalso());
    await c.cargar();

    final error = await c.agregarFoto(
      XFile.fromData(Uint8List(3), name: 'foto.PNG', path: 'foto.PNG'),
    );

    expect(error, isNull);
    expect(c.galeria.first, 'subida.PNG');
    expect(c.subiendoFoto, isFalse);
  });

  test('agregar foto sin permiso devuelve el mensaje de error', () async {
    final service = _TallerServiceFalso()
      ..errorAlSubir = StorageException('denied', statusCode: '403');
    final c = _crear(service);
    await c.cargar();

    final error = await c.agregarFoto(
      XFile.fromData(Uint8List(3), name: 'a.jpg'),
    );

    expect(error, 'No tienes permiso para subir archivos a este taller.');
    expect(c.galeria.length, 2);
  });

  test('guardar datos actualiza el taller', () async {
    final service = _TallerServiceFalso();
    final c = _crear(service);
    await c.cargar();

    final error = await c.guardarDatos(
      name: 'Nuevo nombre',
      yearsExperience: 7,
    );

    expect(error, isNull);
    expect(c.taller?.name, 'Nuevo nombre');
    expect(c.taller?.yearsExperience, 7);
    expect(c.guardando, isFalse);
  });
}
