import 'package:flutter_test/flutter_test.dart';
import 'package:modistapp/models/pago.dart';
import 'package:modistapp/models/recepcion.dart';
import 'package:modistapp/models/usuario.dart';

Map<String, dynamic> _pedido({String estado = 'En proceso', num precio = 100000, List<num> pagos = const []}) => {
      'id': 'p1',
      'taller_id': 't1',
      'cliente_id': 'c1',
      'estado': estado,
      'precio_total': precio,
      'created_at': '2026-11-10T10:00:00Z',
      'sastre_id': 's1',
      'pagos': [for (final m in pagos) {'monto': m}],
    };

CobroDelDia _cobro(num monto, String metodo) => CobroDelDia.fromJson({
      'monto': monto,
      'metodo': metodo,
      'tipo': 'abono',
      'created_at': '2026-11-12T15:00:00Z',
    });

void main() {
  group('PedidoMostrador', () {
    test('suma los pagos y calcula el saldo', () {
      final p = PedidoMostrador.fromJson(_pedido(pagos: [30000, 20000]));
      expect(p.pagado, 50000);
      expect(p.saldo, 50000);
      expect(p.pedido.sastreId, 's1');
      expect(p.sinCotizar, isFalse);
    });

    test('el saldo nunca es negativo', () {
      expect(PedidoMostrador.fromJson(_pedido(pagos: [150000])).saldo, 0);
    });

    test('pendiente sin precio queda sin cotizar', () {
      final p = PedidoMostrador.fromJson(_pedido(estado: 'Pendiente', precio: 0));
      expect(p.sinCotizar, isTrue);
    });
  });

  test('TotalesCaja suma por medio de pago', () {
    final t = TotalesCaja.de([_cobro(10000, 'efectivo'), _cobro(5000, 'efectivo'), _cobro(20000, 'transferencia')]);
    expect(t.total, 35000);
    expect(t.cobros, 3);
    expect(t.de(MetodoPago.efectivo), 15000);
    expect(t.de(MetodoPago.tarjeta), 0);
  });

  test('MiembroTaller toma el nombre del perfil', () {
    final m = MiembroTaller.fromJson({
      'user_id': 'u1',
      'role': 'tailor',
      'profiles': {'full_name': 'Carlos Pérez'},
    });
    expect(m.nombreCorto, 'Carlos');
    expect(m.rol, AppRole.tailor);
  });
}
