/// Un valor que tuvo una medida de una ficha (tabla historial_medidas; lo
/// registra el servidor cada vez que la medida cambia).
class RegistroMedida {
  final String fichaId;
  final String clave;

  /// null si la medida se borró.
  final String? valor;
  final bool deCamara;
  final DateTime fecha;

  const RegistroMedida({
    required this.fichaId,
    required this.clave,
    this.valor,
    this.deCamara = false,
    required this.fecha,
  });

  /// Creates a [RegistroMedida] from a Supabase JSON row.
  factory RegistroMedida.fromJson(Map<String, dynamic> json) {
    return RegistroMedida(
      fichaId: json['ficha_id'] as String,
      clave: json['clave'] as String,
      valor: json['valor'] as String?,
      deCamara: json['de_camara'] as bool? ?? false,
      fecha: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }

  double? get numero => double.tryParse(valor ?? '');
}

/// Cuánto cambió una medida desde su valor anterior.
class CambioMedida {
  final String clave;
  final double antes;
  final double ahora;

  /// Fecha del valor anterior.
  final DateTime desde;

  /// Fecha del cambio.
  final DateTime fecha;

  const CambioMedida({
    required this.clave,
    required this.antes,
    required this.ahora,
    required this.desde,
    required this.fecha,
  });

  double get diferencia => ahora - antes;

  /// "+2 cm", "−1.5 cm"
  String get texto {
    final d = diferencia.abs();
    final numero = d == d.roundToDouble() ? d.toInt().toString() : d.toStringAsFixed(1);
    return '${diferencia > 0 ? '+' : '−'}$numero';
  }

  /// El último cambio de cada medida que tenga al menos dos valores
  /// distintos, los más recientes primero.
  static List<CambioMedida> recientes(List<RegistroMedida> registros) {
    final porClave = <String, List<RegistroMedida>>{};
    for (final r in registros) {
      if (r.numero != null) porClave.putIfAbsent(r.clave, () => []).add(r);
    }
    final cambios = <CambioMedida>[];
    porClave.forEach((clave, lista) {
      lista.sort((a, b) => a.fecha.compareTo(b.fecha));
      final ultimo = lista.last;
      // El valor anterior distinto al actual
      for (var i = lista.length - 2; i >= 0; i--) {
        if (lista[i].numero != ultimo.numero) {
          cambios.add(CambioMedida(
            clave: clave,
            antes: lista[i].numero!,
            ahora: ultimo.numero!,
            desde: lista[i].fecha,
            fecha: lista[i + 1].fecha,
          ));
          break;
        }
      }
    });
    cambios.sort((a, b) => b.fecha.compareTo(a.fecha));
    return cambios;
  }
}
