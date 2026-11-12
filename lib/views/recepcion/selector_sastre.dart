import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import '../../core/app_error.dart';
import '../../core/app_tema.dart';
import '../../models/recepcion.dart';
import '../../models/usuario.dart';
import '../../services/recepcion_service.dart';

/// Equipo del taller, cargado una vez y compartido por los selectores.
final Map<String, Future<List<MiembroTaller>>> _equipos = {};

Future<List<MiembroTaller>> equipoDelTaller(String tallerId, {bool recargar = false}) {
  if (recargar) _equipos.remove(tallerId);
  return _equipos.putIfAbsent(
    tallerId,
    () => RecepcionService().equipo(tallerId).catchError((Object e) {
      _equipos.remove(tallerId);
      throw e;
    }),
  );
}

/// Lista para elegir quién hace un trabajo o atiende una cita (sastres y
/// administradores del taller). null = sin asignar.
class SelectorSastre extends StatelessWidget {
  final String tallerId;
  final String? valor;
  final ValueChanged<String?>? onCambio;
  final String etiqueta;

  const SelectorSastre({
    super.key,
    required this.tallerId,
    required this.valor,
    required this.onCambio,
    this.etiqueta = 'Sastre asignado',
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MiembroTaller>>(
      future: equipoDelTaller(tallerId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text(mensajeDeError(snapshot.error!), style: const TextStyle(color: AppColors.textGrey));
        }
        final equipo = [
          for (final m in snapshot.data ?? const <MiembroTaller>[])
            if (m.rol != AppRole.receptionist) m,
        ];
        if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator(minHeight: 2);
        final existe = valor == null || equipo.any((m) => m.usuarioId == valor);
        return DropdownButtonFormField<String?>(
          initialValue: existe ? valor : null,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: etiqueta,
            prefixIcon: const Icon(Icons.content_cut_rounded, size: 20),
          ),
          items: [
            const DropdownMenuItem<String?>(value: null, child: Text('Sin asignar')),
            for (final m in equipo)
              DropdownMenuItem<String?>(
                value: m.usuarioId,
                child: Text('${m.nombre}${m.rol == AppRole.admin ? ' · admin' : ''}'),
              ),
          ],
          onChanged: onCambio,
        );
      },
    );
  }
}

/// Nombre del asignado, o "Sin asignar" (para mostrar sin editar).
class NombreSastre extends StatelessWidget {
  final String tallerId;
  final String? usuarioId;

  const NombreSastre({super.key, required this.tallerId, required this.usuarioId});

  @override
  Widget build(BuildContext context) {
    if (usuarioId == null) {
      return const Text('Sin asignar', style: TextStyle(color: AppColors.textGrey));
    }
    return FutureBuilder<List<MiembroTaller>>(
      future: equipoDelTaller(tallerId),
      builder: (context, snapshot) {
        final m = (snapshot.data ?? const <MiembroTaller>[]).where((x) => x.usuarioId == usuarioId).firstOrNull;
        return Text(m?.nombre ?? '…', style: AppTextos.cuerpo.copyWith(fontWeight: FontWeight.w600));
      },
    );
  }
}
