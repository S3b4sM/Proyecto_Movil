import 'package:flutter/material.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';

import '../../services/address_service.dart';
import '../../core/app_colors.dart';

/// Una dirección modificada debe elegirse del buscador antes de guardarla.
class DireccionTallerField extends StatefulWidget {
  final TextEditingController controller;
  final String direccionInicial;
  final double? latitude;
  final double? longitude;
  final void Function(double? latitude, double? longitude) onUbicacion;

  const DireccionTallerField({
    super.key,
    required this.controller,
    required this.direccionInicial,
    required this.latitude,
    required this.longitude,
    required this.onUbicacion,
  });

  @override
  State<DireccionTallerField> createState() => _DireccionTallerFieldState();
}

class _DireccionTallerFieldState extends State<DireccionTallerField> {
  String? _seleccionada;

  @override
  Widget build(BuildContext context) => TypeAheadField<Map<String, dynamic>>(
    controller: widget.controller,
    debounceDuration: const Duration(milliseconds: 500),
    suggestionsCallback: AddressService.buscarDireccionesOSM,
    builder: (context, controller, focusNode) => TextFormField(
      controller: controller,
      focusNode: focusNode,
      onChanged: (_) {
        _seleccionada = null;
        widget.onUbicacion(null, null);
      },
      decoration: InputDecoration(
        labelText: 'Dirección del taller',
        helperText: 'Si cambias la dirección, selecciona una sugerencia.',
        prefixIcon: const Icon(
          Icons.location_on_outlined,
          color: AppColors.primaryGreen,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      validator: (valor) {
        final texto = valor?.trim() ?? '';
        if (texto.isEmpty) return 'Selecciona la dirección del taller';
        if (texto == _seleccionada) return null;
        if (texto == widget.direccionInicial.trim() &&
            widget.latitude != null &&
            widget.longitude != null) {
          widget.onUbicacion(widget.latitude, widget.longitude);
          return null;
        }
        return 'Selecciona una dirección de la lista para ubicar el taller';
      },
    ),
    itemBuilder: (context, sugerencia) => ListTile(
      leading: const Icon(
        Icons.location_on_outlined,
        color: AppColors.primaryGreen,
      ),
      title: Text(sugerencia['direccion'] as String, maxLines: 3),
    ),
    onSelected: (sugerencia) {
      _seleccionada = sugerencia['direccion'] as String;
      widget.controller.text = _seleccionada!;
      widget.onUbicacion(
        (sugerencia['lat'] as num).toDouble(),
        (sugerencia['lng'] as num).toDouble(),
      );
    },
    emptyBuilder: (_) => const Padding(
      padding: EdgeInsets.all(12),
      child: Text(
        'No se encontraron direcciones. Revisa la búsqueda y tu conexión.',
      ),
    ),
  );
}
