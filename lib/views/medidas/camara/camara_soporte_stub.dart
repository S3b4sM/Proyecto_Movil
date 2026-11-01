import 'package:flutter/widgets.dart';
import '../../../core/medicion_corporal.dart';
import 'config_medicion.dart';

// En la web (Chrome) no hay detección del cuerpo: la cámara se usa en la
// app de Android y iPhone.

bool get camaraDisponible => false;

Future<Map<String, MedidaEstimada>?> capturarMedidas(
  BuildContext context,
  ConfigMedicion config,
) async =>
    null;
