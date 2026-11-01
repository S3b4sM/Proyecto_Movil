import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/medicion_corporal.dart';
import 'camara_medicion_view.dart';
import 'config_medicion.dart';

// ML Kit (detección del cuerpo) solo funciona en Android y iPhone.

bool get camaraDisponible => Platform.isAndroid || Platform.isIOS;

Future<Map<String, MedidaEstimada>?> capturarMedidas(
  BuildContext context,
  ConfigMedicion config,
) {
  return Navigator.of(context).push<Map<String, MedidaEstimada>>(
    MaterialPageRoute(builder: (_) => CamaraMedicionView(config: config)),
  );
}
