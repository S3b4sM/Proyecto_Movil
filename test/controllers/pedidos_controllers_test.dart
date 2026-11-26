import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/controllers/nuevo_pedido_controller.dart';
import 'package:modistapp/controllers/pedido_detalle_controller.dart';
import 'package:modistapp/controllers/tailor_orders_controller.dart';
import 'package:modistapp/core/formatos.dart';
import 'package:modistapp/models/cliente.dart';
import 'package:modistapp/models/pago.dart';
import 'package:modistapp/models/pedido.dart';
import 'package:modistapp/models/prenda.dart';
import 'package:modistapp/models/usuario.dart';
import 'package:modistapp/services/catalogo_service.dart';
import 'package:modistapp/services/cliente_service.dart';
import 'package:modistapp/services/pedido_service.dart';
import 'package:modistapp/services/taller_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _clienteFalso = SupabaseClient('http://localhost', 'test-key');
final _hoy = DateTime(2026, 10, 27, 10);

Pedido _pedido(
  String id,
  EstadoPedido estado, {
  int? dias,
  String cliente = 'Cliente',
  double precio = 0,
  int creadoHaceDias = 0,
}) =>
    Pedido(
      id: id,
      tallerId: 't1',
      clienteId: 'c-$id',
      estado: estado,
      precioTotal: precio,
      clienteNombre: cliente,
      createdAt: _hoy.subtract(Duration(days: creadoHaceDias)),
      fechaEntrega: dias == null ? null : DateTime(2026, 10, 27 + dias),
    );

class _PedidoServiceFalso extends PedidoService {
  _PedidoServiceFalso({this.pedidos = const [], this.pagos = const []})
      : super(client: _clienteFalso);

  List<Pedido> pedidos;
  List<Pago> pagos;
  Object? error;
  bool eliminado = false;

  @override
  Future<List<Pedido>> obtenerPedidos(String tallerId) async => pedidos;

  @override
  Future<List<Pago>> obtenerPagos(String pedidoId) async => pagos;

  @override
  Future<Pedido> cambiarEstado(String pedidoId, EstadoPedido estado) async {
    if (error != null) throw error!;
    return _pedido(pedidoId, estado, precio: 100000);
  }

  @override
  Future<Pago> registrarPago({
    required String tallerId,
    required String pedidoId,
    required double monto,
    required TipoPago tipo,
    required MetodoPago metodo,
  }) async =>
      Pago(id: 'p', pedidoId: pedidoId, monto: monto, tipo: tipo, metodo: metodo, createdAt: _hoy);

  @override
  Future<void> eliminarPedido(String pedidoId) async {
    if (error != null) throw error!;
    eliminado = true;
  }

  @override
  Future<Pedido> crearPedido({
    required String tallerId,
    required String clienteId,
    String? prendaId,
    required double precioTotal,
    DateTime? fechaEntrega,
    String? observaciones,
  }) async {
    if (error != null) throw error!;
    prendaUsada = prendaId;
    return _pedido('nuevo', EstadoPedido.pendiente, precio: precioTotal);
  }

  String? prendaUsada;
}

class _CatalogoServiceFalso extends CatalogoService {
  _CatalogoServiceFalso() : super(client: _clienteFalso);

  final creadas = <Prenda>[];

  @override
  Future<Prenda> crear({
    required String tallerId,
    required String nombre,
    String? tipo,
    String? descripcion,
    double precioBase = 0,
    String? imagenUrl,
  }) async {
    final p = Prenda(
      id: 'nueva-${creadas.length}',
      tallerId: tallerId,
      nombre: nombre,
      tipo: tipo,
      precioBase: precioBase,
    );
    creadas.add(p);
    return p;
  }
}

class _ClienteServiceFalso extends ClienteService {
  _ClienteServiceFalso() : super(client: _clienteFalso);

  @override
  Future<List<Cliente>> obtenerClientes(String tallerId) async =>
      [const Cliente(id: 'c1', tallerId: 't1', nombreCompleto: 'Carla Ruiz')];
}

class _TallerServiceFalso extends TallerService {
  _TallerServiceFalso() : super(client: _clienteFalso);

  @override
  Future<List<Prenda>> obtenerCatalogo(String tallerId) async =>
      [const Prenda(id: 'pr1', tallerId: 't1', nombre: 'Traje', precioBase: 350000)];

  @override
  Future<int> diasAnticipacion(String tallerId) async => 5;
}

void main() {
  group('TailorOrdersController', () {
    final pedidos = [
      _pedido('entregado', EstadoPedido.entregado, dias: -5, cliente: 'Ana', creadoHaceDias: 9),
      _pedido('sinFecha', EstadoPedido.pendiente, cliente: 'Beto'),
      _pedido('lejos', EstadoPedido.enProceso, dias: 8, cliente: 'Carla Ruiz'),
      _pedido('atrasado', EstadoPedido.terminado, dias: -1, cliente: 'Dario'),
      _pedido('pronto', EstadoPedido.pendiente, dias: 1, cliente: 'Elena'),
    ];

    TailorOrdersController crear() => TailorOrdersController(
          tallerId: 't1',
          pedidoService: _PedidoServiceFalso(pedidos: pedidos),
          reloj: () => _hoy,
        );

    test('ordena: activos por fecha, sin fecha después, entregados al final',
        () async {
      final c = crear();
      await c.cargar();
      expect(c.visibles.map((p) => p.id),
          ['atrasado', 'pronto', 'lejos', 'sinFecha', 'entregado']);
    });

    test('filtra por estado y cuenta', () async {
      final c = crear();
      await c.cargar();
      c.cambiarFiltro(EstadoPedido.pendiente);
      expect(c.visibles.map((p) => p.id), ['pronto', 'sinFecha']);
      expect(c.contar(null), 5);
      expect(c.contar(EstadoPedido.pendiente), 2);
    });

    test('busca por nombre de cliente sin distinguir mayúsculas', () async {
      final c = crear();
      await c.cargar();
      c.buscar('carla');
      expect(c.visibles.single.id, 'lejos');
    });

    test('actualizarLocal reemplaza o agrega; quitarLocal elimina', () async {
      final c = crear();
      await c.cargar();
      c.actualizarLocal(_pedido('lejos', EstadoPedido.terminado, dias: 8));
      expect(c.pedidos.firstWhere((p) => p.id == 'lejos').estado,
          EstadoPedido.terminado);
      c.actualizarLocal(_pedido('nuevo', EstadoPedido.pendiente));
      expect(c.pedidos.length, 6);
      c.quitarLocal('nuevo');
      expect(c.pedidos.length, 5);
    });
  });

  group('PedidoDetalleController', () {
    test('avanza al siguiente estado', () async {
      final c = PedidoDetalleController(
        pedido: _pedido('p1', EstadoPedido.pendiente),
        rol: AppRole.tailor,
        pedidoService: _PedidoServiceFalso(),
      );
      expect(await c.avanzarEstado(), isNull);
      expect(c.pedido.estado, EstadoPedido.enProceso);
    });

    test('no avanza un pedido entregado', () async {
      final c = PedidoDetalleController(
        pedido: _pedido('p1', EstadoPedido.entregado),
        rol: AppRole.admin,
        pedidoService: _PedidoServiceFalso(),
      );
      expect(await c.avanzarEstado(), 'El pedido ya fue entregado.');
    });

    test('calcula pagado, saldo y progreso; registra pagos', () async {
      final c = PedidoDetalleController(
        pedido: _pedido('p1', EstadoPedido.enProceso, precio: 100000),
        rol: AppRole.receptionist,
        pedidoService: _PedidoServiceFalso(pagos: [
          Pago(id: 'a', pedidoId: 'p1', monto: 30000, createdAt: _hoy),
        ]),
      );
      await c.cargarPagos();
      expect(c.totalPagado, 30000);
      expect(c.saldo, 70000);
      expect(c.progresoPago, closeTo(0.3, 0.001));

      expect(await c.registrarPago(
        monto: 70000,
        tipo: TipoPago.pagoFinal,
        metodo: MetodoPago.transferencia,
      ), isNull);
      expect(c.saldo, 0);
      expect(c.progresoPago, 1);
    });

    test('el sastre no ve finanzas; elimina solo pedidos no terminados', () async {
      final service = _PedidoServiceFalso(pagos: [
        Pago(id: 'a', pedidoId: 'p1', monto: 1, createdAt: _hoy),
      ]);
      PedidoDetalleController de(EstadoPedido estado) => PedidoDetalleController(
            pedido: _pedido('p1', estado),
            rol: AppRole.tailor,
            pedidoService: service,
          );
      final c = de(EstadoPedido.pendiente);
      await c.cargarPagos();
      expect(c.puedeVerFinanzas, isFalse);
      expect(c.pagos, isEmpty);
      expect(c.puedeEliminar, isTrue);
      expect(de(EstadoPedido.enProceso).puedeEliminar, isTrue);
      expect(de(EstadoPedido.terminado).puedeEliminar, isFalse);
      expect(de(EstadoPedido.entregado).puedeEliminar, isFalse);

      expect(await c.eliminar(), isNull);
      expect(service.eliminado, isTrue);
    });

    test('devuelve el error legible si falla', () async {
      final service = _PedidoServiceFalso()
        ..error = const PostgrestException(message: 'x', code: '42501');
      final c = PedidoDetalleController(
        pedido: _pedido('p1', EstadoPedido.pendiente),
        rol: AppRole.admin,
        pedidoService: service,
      );
      expect(await c.eliminar(), 'No tienes permiso para realizar esta acción.');
      expect(c.procesando, isFalse);
    });
  });

  group('NuevoPedidoController', () {
    test('carga clientes y prendas y sugiere el precio', () async {
      final c = NuevoPedidoController(
        tallerId: 't1',
        clienteService: _ClienteServiceFalso(),
        tallerService: _TallerServiceFalso(),
        pedidoService: _PedidoServiceFalso(),
      );
      await c.cargar();
      expect(c.clientes.single.nombreCompleto, 'Carla Ruiz');
      expect(c.precioDe('pr1'), 350000);
      expect(c.precioDe(null), 0);
      // La anticipación del taller bloquea el calendario del formulario
      expect(c.diasAnticipacion, 5);

      expect(await c.crear(clienteId: 'c1', precioTotal: 120000), isNull);
      expect(c.creado?.precioTotal, 120000);
      expect(c.guardando, isFalse);
    });

    test('ofrece prendas comunes y agrega una nueva con su precio', () async {
      final catalogo = _CatalogoServiceFalso();
      final pedidos = _PedidoServiceFalso();
      final c = NuevoPedidoController(
        tallerId: 't1',
        clienteService: _ClienteServiceFalso(),
        tallerService: _TallerServiceFalso(),
        pedidoService: pedidos,
        catalogoService: catalogo,
      );
      await c.cargar();
      // "Traje" ya está en el catálogo: no se repite entre las comunes
      expect(c.comunesDisponibles, contains('Pantalón'));
      expect(c.comunesDisponibles, isNot(contains('Traje')));
      expect(c.nombresUsados, containsAll(['traje', 'blusa']));

      // Agregar una prenda o servicio con su precio
      expect(await c.agregarPrenda('Guayabera', 90000), isNull);
      expect(c.agregada?.nombre, 'Guayabera');
      expect(c.agregada?.tipo, Prenda.tipoServicio);
      expect(c.precioDe(c.agregada!.id), 90000);
      expect(c.prendas.map((p) => p.nombre), ['Guayabera', 'Traje']);

      // Una prenda común se agrega al catálogo al guardar el pedido
      expect(await c.crear(clienteId: 'c1', prendaComun: 'Pantalón', precioTotal: 60000), isNull);
      expect(catalogo.creadas.last.nombre, 'Pantalón');
      expect(catalogo.creadas.last.precioBase, 60000);
      expect(pedidos.prendaUsada, catalogo.creadas.last.id);
      expect(c.comunesDisponibles, isNot(contains('Pantalón')));
    });
  });

  test('formato de moneda', () {
    expect(moneda(0), r'$0');
    expect(moneda(950), r'$950');
    expect(moneda(45000), r'$45.000');
    expect(moneda(1250000), r'$1.250.000');
  });
}
