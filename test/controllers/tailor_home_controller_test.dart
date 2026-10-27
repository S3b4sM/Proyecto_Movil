import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/controllers/tailor_home_controller.dart';
import 'package:modistapp/core/formatos.dart';
import 'package:modistapp/models/pedido.dart';
import 'package:modistapp/models/taller.dart';
import 'package:modistapp/services/auth_service.dart';
import 'package:modistapp/services/pedido_service.dart';
import 'package:modistapp/services/taller_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _clienteFalso = SupabaseClient('http://localhost', 'test-key');
final _hoy = DateTime(2026, 10, 26, 10);

Pedido _pedido(String id, EstadoPedido estado, {int? dias}) => Pedido(
      id: id,
      tallerId: 't1',
      clienteId: 'c1',
      estado: estado,
      createdAt: _hoy,
      fechaEntrega: dias == null ? null : DateTime(2026, 10, 26 + dias),
    );

class _TallerServiceFalso extends TallerService {
  _TallerServiceFalso() : super(client: _clienteFalso);

  @override
  Future<Taller> obtenerTaller(String tallerId) async => Taller(
      id: tallerId, ownerId: 'u1', name: 'Taller Ana', createdAt: _hoy);
}

class _PedidoServiceFalso extends PedidoService {
  _PedidoServiceFalso(this.pedidos, {this.error}) : super(client: _clienteFalso);

  final List<Pedido> pedidos;
  final Object? error;

  @override
  Future<List<Pedido>> obtenerPedidos(String tallerId) async {
    if (error != null) throw error!;
    return pedidos;
  }
}

TailorHomeController _crear(List<Pedido> pedidos, {Object? error}) =>
    TailorHomeController(
      tallerId: 't1',
      tallerService: _TallerServiceFalso(),
      pedidoService: _PedidoServiceFalso(pedidos, error: error),
      authService: AuthService(client: _clienteFalso),
      reloj: () => _hoy,
    );

void main() {
  test('cuenta los pedidos por estado', () async {
    final c = _crear([
      _pedido('1', EstadoPedido.pendiente),
      _pedido('2', EstadoPedido.pendiente),
      _pedido('3', EstadoPedido.enProceso),
      _pedido('4', EstadoPedido.entregado),
    ]);
    await c.cargar();

    expect(c.contar(EstadoPedido.pendiente), 2);
    expect(c.contar(EstadoPedido.enProceso), 1);
    expect(c.contar(EstadoPedido.terminado), 0);
  });

  test('próximas entregas: atrasados primero, sin entregados ni sin fecha',
      () async {
    final c = _crear([
      _pedido('lejos', EstadoPedido.pendiente, dias: 9),
      _pedido('hoy', EstadoPedido.enProceso, dias: 0),
      _pedido('atrasado', EstadoPedido.terminado, dias: -2),
      _pedido('entregado', EstadoPedido.entregado, dias: -1),
      _pedido('sin fecha', EstadoPedido.pendiente),
    ]);
    await c.cargar();

    expect(c.proximasEntregas.map((p) => p.id), ['atrasado', 'hoy', 'lejos']);
    expect(c.activosSinFecha, 1);
  });

  test('muestra como máximo 5 entregas', () async {
    final c = _crear([
      for (var i = 0; i < 8; i++) _pedido('$i', EstadoPedido.pendiente, dias: i),
    ]);
    await c.cargar();
    expect(c.proximasEntregas.length, TailorHomeController.maxProximasEntregas);
  });

  test('un error al cargar queda como mensaje legible', () async {
    final c = _crear([], error: const PostgrestException(message: 'x', code: '42501'));
    await c.cargar();

    expect(c.errorCarga, 'No tienes permiso para realizar esta acción.');
    expect(c.cargando, isFalse);
  });

  test('textos de fecha en español', () {
    expect(textoEntrega(0), 'Hoy');
    expect(textoEntrega(1), 'Mañana');
    expect(textoEntrega(4), 'En 4 días');
    expect(textoEntrega(-1), 'Atrasado 1 día');
    expect(textoEntrega(-3), 'Atrasado 3 días');
    expect(fechaLarga(_hoy), 'Lunes, 26 de octubre');
    expect(fechaCorta(_hoy), '26 oct');
    expect(saludo(DateTime(2026, 1, 1, 8)), 'Buenos días');
    expect(saludo(DateTime(2026, 1, 1, 15)), 'Buenas tardes');
    expect(saludo(DateTime(2026, 1, 1, 21)), 'Buenas noches');
  });
}
