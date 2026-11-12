import 'pago.dart';
import 'pedido.dart';
import 'usuario.dart';

/// Persona del equipo del taller (para asignar trabajos y citas).
class MiembroTaller {
  final String usuarioId;
  final String nombre;
  final AppRole rol;

  const MiembroTaller({required this.usuarioId, required this.nombre, required this.rol});

  factory MiembroTaller.fromJson(Map<String, dynamic> json) {
    final perfil = json['profiles'] as Map<String, dynamic>?;
    final nombre = (perfil?['full_name'] as String?)?.trim() ?? '';
    return MiembroTaller(
      usuarioId: json['user_id'] as String,
      nombre: nombre.isEmpty ? 'Sin nombre' : nombre,
      rol: AppRole.fromString(json['role'] as String? ?? 'tailor'),
    );
  }

  /// "Carlos Pérez" -> "Carlos".
  String get nombreCorto => nombre.split(RegExp(r'\s+')).first;
}

/// Pedido visto desde el mostrador: con lo pagado y lo que falta cobrar.
class PedidoMostrador {
  final Pedido pedido;
  final double pagado;

  const PedidoMostrador({required this.pedido, this.pagado = 0});

  factory PedidoMostrador.fromJson(Map<String, dynamic> json) {
    final pagos = (json['pagos'] as List?) ?? const [];
    final pagado = pagos.fold<double>(0, (s, p) => s + ((p as Map)['monto'] as num).toDouble());
    return PedidoMostrador(pedido: Pedido.fromJson(json), pagado: pagado);
  }

  double get saldo {
    final falta = pedido.precioTotal - pagado;
    return falta < 0 ? 0 : falta;
  }

  /// Solicitud del cliente que aún no tiene precio.
  bool get sinCotizar => pedido.estado == EstadoPedido.pendiente && pedido.precioTotal == 0;
}

/// Un cobro del día para la caja.
class CobroDelDia {
  final double monto;
  final MetodoPago metodo;
  final TipoPago tipo;
  final DateTime hora;
  final String encargo;
  final String cliente;

  const CobroDelDia({
    required this.monto,
    required this.metodo,
    required this.tipo,
    required this.hora,
    required this.encargo,
    required this.cliente,
  });

  factory CobroDelDia.fromJson(Map<String, dynamic> json) {
    final pedido = json['pedidos'] as Map<String, dynamic>?;
    final prenda = pedido?['catalogo_prendas'] as Map<String, dynamic>?;
    final cliente = pedido?['clientes'] as Map<String, dynamic>?;
    return CobroDelDia(
      monto: (json['monto'] as num).toDouble(),
      metodo: MetodoPago.fromString(json['metodo'] as String? ?? 'otro'),
      tipo: TipoPago.fromString(json['tipo'] as String? ?? 'abono'),
      hora: DateTime.parse(json['created_at'] as String).toLocal(),
      encargo: Pedido.tituloEncargo(prenda?['nombre'] as String?, pedido?['observaciones'] as String?),
      cliente: cliente?['nombre_completo'] as String? ?? 'Cliente',
    );
  }
}

/// Totales de la caja por medio de pago.
class TotalesCaja {
  final Map<MetodoPago, double> porMetodo;
  final int cobros;

  const TotalesCaja({this.porMetodo = const {}, this.cobros = 0});

  factory TotalesCaja.de(Iterable<CobroDelDia> cobros) {
    final mapa = <MetodoPago, double>{};
    var n = 0;
    for (final c in cobros) {
      mapa[c.metodo] = (mapa[c.metodo] ?? 0) + c.monto;
      n++;
    }
    return TotalesCaja(porMetodo: mapa, cobros: n);
  }

  double get total => porMetodo.values.fold(0, (s, v) => s + v);
  double de(MetodoPago m) => porMetodo[m] ?? 0;
}

/// Cierre de caja guardado (tabla cierres_caja).
class CierreCaja {
  final DateTime fecha;
  final double total;
  final int cobros;
  final String? notas;

  const CierreCaja({required this.fecha, required this.total, required this.cobros, this.notas});

  factory CierreCaja.fromJson(Map<String, dynamic> json) => CierreCaja(
        fecha: DateTime.parse(json['fecha'] as String),
        total: (json['total'] as num).toDouble(),
        cobros: (json['cobros'] as num?)?.toInt() ?? 0,
        notas: json['notas'] as String?,
      );
}
