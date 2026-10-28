import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:modistapp/controllers/sastre_perfil_controller.dart';
import 'package:modistapp/controllers/tailor_orders_controller.dart';
import 'package:modistapp/core/formatos.dart';
import 'package:modistapp/models/pedido.dart';
import 'package:modistapp/models/prenda.dart';
import 'package:modistapp/models/taller.dart';
import 'package:modistapp/models/usuario.dart';
import 'package:modistapp/services/auth_service.dart';
import 'package:modistapp/services/catalogo_service.dart';
import 'package:modistapp/services/pedido_service.dart';
import 'package:modistapp/services/perfil_service.dart';
import 'package:modistapp/services/taller_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _clienteFalso = SupabaseClient('http://localhost', 'test-key');
final _hoy = DateTime(2026, 10, 27);

Usuario _usuario({
  String nombre = 'Ana María López',
  String? phone,
  String? avatar,
  String? portada,
}) =>
    Usuario(
      id: 'u1',
      email: 'ana@taller.com',
      fullName: nombre,
      phone: phone,
      avatarUrl: avatar,
      portadaUrl: portada,
      createdAt: _hoy,
    );

XFile _foto(String nombre) =>
    XFile.fromData(Uint8List(3), name: nombre, path: nombre);

class _PerfilFalso extends PerfilService {
  _PerfilFalso() : super(client: _clienteFalso);

  Object? error;
  String? contrasena;
  final fotos = <String>[];

  @override
  Future<Usuario> obtenerMiPerfil() async => _usuario();

  @override
  Future<Usuario> actualizarMiPerfil({
    required String fullName,
    String? phone,
    String? city,
  }) async {
    if (error != null) throw error!;
    return _usuario(nombre: fullName, phone: phone);
  }

  @override
  Future<Usuario> cambiarFoto(
    FotoPerfil tipo,
    Uint8List bytes,
    String extension,
  ) async {
    if (error != null) throw error!;
    fotos.add('${tipo.name}.$extension');
    return tipo == FotoPerfil.avatar
        ? _usuario(avatar: 'avatar.$extension')
        : _usuario(portada: 'portada.$extension');
  }

  @override
  Future<void> cambiarContrasena(String nueva) async {
    if (error != null) throw error!;
    contrasena = nueva;
  }
}

class _TallerFalso extends TallerService {
  _TallerFalso() : super(client: _clienteFalso);

  @override
  Future<Taller> obtenerTaller(String tallerId) async =>
      Taller(id: tallerId, ownerId: 'o', name: 'Taller de Sara', createdAt: _hoy);
}

class _CatalogoFalso extends CatalogoService {
  _CatalogoFalso() : super(client: _clienteFalso);

  final subidas = <String>[];
  Object? error;

  @override
  Future<List<Prenda>> obtenerCatalogo(String tallerId) async => const [
        Prenda(id: 'mio', tallerId: 't', nombre: 'Camisa', creadoPor: 'u1'),
        Prenda(id: 'ajeno', tallerId: 't', nombre: 'Traje', creadoPor: 'otro'),
      ];

  @override
  Future<String> subirImagen(String tallerId, Uint8List bytes, String extension) async {
    subidas.add(extension);
    return 'https://img/$extension';
  }

  @override
  Future<Prenda> crear({
    required String tallerId,
    required String nombre,
    String? tipo,
    String? descripcion,
    double precioBase = 0,
    String? imagenUrl,
  }) async =>
      Prenda(
        id: 'nuevo',
        tallerId: tallerId,
        nombre: nombre,
        precioBase: precioBase,
        imagenUrl: imagenUrl,
        creadoPor: 'u1',
      );

  @override
  Future<Prenda> actualizar(
    String prendaId, {
    required String nombre,
    String? tipo,
    String? descripcion,
    double precioBase = 0,
    String? imagenUrl,
  }) async =>
      Prenda(
        id: prendaId,
        tallerId: 't',
        nombre: nombre,
        precioBase: precioBase,
        imagenUrl: imagenUrl,
        creadoPor: 'u1',
      );

  @override
  Future<void> eliminar(String prendaId) async {
    if (error != null) throw error!;
  }
}

class _PedidosFalso extends PedidoService {
  _PedidosFalso() : super(client: _clienteFalso);

  Pedido _p(String id, EstadoPedido e) =>
      Pedido(id: id, tallerId: 't', clienteId: 'c', estado: e, createdAt: _hoy);

  @override
  Future<List<Pedido>> obtenerPedidos(String tallerId) async => [
        _p('1', EstadoPedido.pendiente),
        _p('2', EstadoPedido.enProceso),
        _p('3', EstadoPedido.enProceso),
        _p('4', EstadoPedido.terminado),
        _p('5', EstadoPedido.entregado),
      ];
}

SastrePerfilController _crear(
  _PerfilFalso perfil, {
  AppRole rol = AppRole.tailor,
  _CatalogoFalso? catalogo,
}) =>
    SastrePerfilController(
      tallerId: 't',
      rol: rol,
      perfilService: perfil,
      tallerService: _TallerFalso(),
      catalogoService: catalogo ?? _CatalogoFalso(),
      pedidoService: _PedidosFalso(),
      authService: AuthService(client: _clienteFalso),
    );

void main() {
  test('carga perfil, taller, catálogo y resumen de pedidos', () async {
    final c = _crear(_PerfilFalso());
    await c.cargar();

    expect(c.perfil?.iniciales, 'AM');
    expect(c.taller?.name, 'Taller de Sara');
    expect(c.catalogo.map((t) => t.id), ['mio', 'ajeno']);
    expect(c.pedidosActivos, 4);
    expect(c.contar(EstadoPedido.enProceso), 2);
    expect(c.contar(EstadoPedido.terminado), 1);
    expect(c.errorCarga, isNull);
  });

  test('cambia la foto de perfil y la de portada', () async {
    final perfil = _PerfilFalso();
    final c = _crear(perfil);
    await c.cargar();

    expect(await c.cambiarFoto(FotoPerfil.avatar, _foto('yo.png')), isNull);
    expect(c.perfil?.avatarUrl, 'avatar.png');
    expect(c.subiendoAvatar, isFalse);

    expect(await c.cambiarFoto(FotoPerfil.portada, _foto('taller.jpg')), isNull);
    expect(c.perfil?.portadaUrl, 'portada.jpg');
    expect(perfil.fotos, ['avatar.png', 'portada.jpg']);
    expect(c.subiendoPortada, isFalse);
  });

  test('error al subir foto queda legible', () async {
    final perfil = _PerfilFalso()
      ..error = StorageException('denied', statusCode: '403');
    final c = _crear(perfil);
    await c.cargar();
    expect(await c.cambiarFoto(FotoPerfil.avatar, _foto('a.jpg')),
        'No tienes permiso para subir archivos a este taller.');
  });

  test('el sastre solo edita sus trabajos; el admin todos; recepción ninguno',
      () async {
    final sastre = _crear(_PerfilFalso());
    await sastre.cargar();
    expect(sastre.puedeAgregarTrabajos, isTrue);
    expect(sastre.puedeEditar(sastre.catalogo[0]), isTrue);
    expect(sastre.puedeEditar(sastre.catalogo[1]), isFalse);

    final admin = _crear(_PerfilFalso(), rol: AppRole.admin);
    await admin.cargar();
    expect(admin.puedeEditar(admin.catalogo[1]), isTrue);

    final recepcion = _crear(_PerfilFalso(), rol: AppRole.receptionist);
    await recepcion.cargar();
    expect(recepcion.puedeAgregarTrabajos, isFalse);
    expect(recepcion.puedeEditar(recepcion.catalogo[0]), isFalse);
  });

  test('agrega, edita y elimina trabajos del catálogo', () async {
    final catalogo = _CatalogoFalso();
    final c = _crear(_PerfilFalso(), catalogo: catalogo);
    await c.cargar();

    expect(await c.guardarTrabajo(
      nombre: 'Vestido de gala',
      precioBase: 480000,
      imagen: _foto('vestido.webp'),
    ), isNull);
    expect(c.catalogo.first.nombre, 'Vestido de gala');
    expect(c.catalogo.first.imagenUrl, 'https://img/webp');
    expect(catalogo.subidas, ['webp']);

    // Editar sin foto nueva conserva la anterior
    final nuevo = c.catalogo.first;
    expect(await c.guardarTrabajo(existente: nuevo, nombre: 'Vestido largo'), isNull);
    expect(c.catalogo.first.nombre, 'Vestido largo');
    expect(c.catalogo.first.imagenUrl, 'https://img/webp');
    expect(catalogo.subidas.length, 1);

    expect(await c.eliminarTrabajo(c.catalogo.first), isNull);
    expect(c.catalogo.map((t) => t.id), ['mio', 'ajeno']);
    expect(c.guardando, isFalse);
  });

  test('eliminar un trabajo ajeno devuelve el error', () async {
    final catalogo = _CatalogoFalso()
      ..error = const PostgrestException(message: 'x', code: '42501');
    final c = _crear(_PerfilFalso(), catalogo: catalogo);
    await c.cargar();
    expect(await c.eliminarTrabajo(c.catalogo[1]),
        'No tienes permiso para realizar esta acción.');
    expect(c.catalogo.length, 2);
  });

  test('guardar perfil y cambiar contraseña', () async {
    final perfil = _PerfilFalso();
    final c = _crear(perfil);
    await c.cargar();

    expect(await c.guardarPerfil(fullName: 'Ana Pérez', phone: '300'), isNull);
    expect(c.perfil?.fullName, 'Ana Pérez');
    expect(await c.cambiarContrasena('nueva123'), isNull);
    expect(perfil.contrasena, 'nueva123');

    perfil.error = const AuthException(
      'New password should be different from the old password.',
    );
    expect(await c.cambiarContrasena('nueva123'),
        'La nueva contraseña debe ser distinta de la actual.');
  });

  test('filtro Activos de Pedidos: excluye entregados y se combina bien', () async {
    final pedidos = TailorOrdersController(
      tallerId: 't',
      pedidoService: _PedidosFalso(),
    );
    await pedidos.cargar();

    pedidos.verActivos();
    expect(pedidos.visibles.map((p) => p.id).toSet(), {'1', '2', '3', '4'});
    expect(pedidos.contarActivos, 4);

    pedidos.cambiarFiltro(EstadoPedido.terminado);
    expect(pedidos.soloActivos, isFalse);
    expect(pedidos.visibles.single.id, '4');

    pedidos.cambiarFiltro(null);
    expect(pedidos.visibles.length, 5);
  });

  test('etiquetas, iniciales y fecha con año', () {
    expect(AppRole.tailor.etiqueta, 'Sastre');
    expect(AppRole.receptionist.etiqueta, 'Recepción');
    expect(_usuario(nombre: '').iniciales, 'A');
    expect(_usuario(nombre: 'Sara').iniciales, 'S');
    expect(fechaConAnio(DateTime(2026, 3, 14)), '14 de marzo de 2026');
  });
}
