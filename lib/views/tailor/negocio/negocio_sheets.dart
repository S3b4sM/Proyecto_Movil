import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../controllers/tailor_profile_controller.dart';
import '../../../core/app_colors.dart';
import '../../../core/formatos.dart';
import '../../../models/prenda.dart';
import '../../../models/servicio_taller.dart';
import '../../../models/taller.dart';
import '../../../shared/widgets/formulario_widgets.dart';
import '../../../shared/widgets/direccion_taller_field.dart';

// Hojas inferiores de "Mi Negocio": editar perfil, horario, servicios,
// trabajos del catálogo y opciones de una foto. Todas devuelven true
// cuando guardaron algo.

Future<T?> _abrir<T>(BuildContext context, Widget hoja) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => hoja,
  );
}

/// Elige una imagen desde los archivos del dispositivo.
Future<XFile?> elegirImagen() => ImagePicker().pickImage(
  source: ImageSource.gallery,
  imageQuality: 80,
  maxWidth: 1600,
);

void mostrarAviso(BuildContext context, String? error, String exito) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(error ?? exito),
      backgroundColor: error == null ? AppColors.verde : AppColors.error,
    ),
  );
}

Future<bool> confirmarEliminar(
  BuildContext context,
  String titulo,
  String mensaje,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
      content: Text(mensaje),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          child: const Text('Eliminar'),
        ),
      ],
    ),
  );
  return ok == true;
}

// ==========================================
// OPCIONES DE UNA FOTO (portada, logo)
// ==========================================

enum AccionFoto { cambiar, eliminar }

/// Hoja con "Cambiar desde archivos" y, si hay foto, "Eliminar".
Future<AccionFoto?> mostrarOpcionesFoto(
  BuildContext context, {
  required String titulo,
  required bool tieneFoto,
}) {
  return _abrir<AccionFoto>(
    context,
    HojaInferior(
      titulo: titulo,
      child: Builder(
        builder: (ctx) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.folder_open_outlined,
                color: AppColors.verde,
              ),
              title: Text(
                tieneFoto ? 'Cambiar desde archivos' : 'Subir desde archivos',
              ),
              onTap: () => Navigator.pop(ctx, AccionFoto.cambiar),
            ),
            if (tieneFoto)
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: AppColors.error,
                ),
                title: const Text(
                  'Eliminar',
                  style: TextStyle(color: AppColors.error),
                ),
                onTap: () => Navigator.pop(ctx, AccionFoto.eliminar),
              ),
          ],
        ),
      ),
    ),
  );
}

// ==========================================
// EDITAR PERFIL DEL NEGOCIO
// ==========================================

Future<bool?> mostrarEditarNegocio(
  BuildContext context,
  TailorProfileController controller,
) => _abrir<bool>(context, _EditarNegocioSheet(controller: controller));

class _EditarNegocioSheet extends StatefulWidget {
  final TailorProfileController controller;
  const _EditarNegocioSheet({required this.controller});

  @override
  State<_EditarNegocioSheet> createState() => _EditarNegocioSheetState();
}

class _EditarNegocioSheetState extends State<_EditarNegocioSheet> {
  final _formKey = GlobalKey<FormState>();
  late final Taller _taller = widget.controller.taller!;
  late final _nombre = TextEditingController(text: _taller.name);
  late final _especialidad = TextEditingController(
    text: _taller.specialty ?? '',
  );
  late final _descripcion = TextEditingController(
    text: _taller.description ?? '',
  );
  late final _direccion = TextEditingController(text: _taller.address ?? '');
  late double? _latitude = _taller.latitude;
  late double? _longitude = _taller.longitude;
  late final _telefono = TextEditingController(text: _taller.phone ?? '');
  late final _anios = TextEditingController(
    text: _taller.yearsExperience == 0 ? '' : '${_taller.yearsExperience}',
  );

  @override
  void dispose() {
    for (final c in [
      _nombre,
      _especialidad,
      _descripcion,
      _direccion,
      _telefono,
      _anios,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    final error = await widget.controller.guardarDatos(
      name: _nombre.text,
      specialty: _especialidad.text,
      description: _descripcion.text,
      address: _direccion.text,
      latitude: _latitude,
      longitude: _longitude,
      phone: _telefono.text,
      yearsExperience: int.tryParse(_anios.text.trim()) ?? 0,
    );
    if (!mounted) return;
    if (error != null) return mostrarAviso(context, error, '');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return HojaInferior(
      titulo: 'Editar perfil',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _nombre,
              textCapitalization: TextCapitalization.words,
              decoration: decoracionCampo(
                'Nombre del taller',
                Icons.storefront_outlined,
              ),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Escribe el nombre' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _especialidad,
              textCapitalization: TextCapitalization.sentences,
              decoration: decoracionCampo('Especialidad', Icons.content_cut),
            ),
            const SizedBox(height: 12),
            DireccionTallerField(
              controller: _direccion,
              direccionInicial: _taller.address ?? '',
              latitude: _taller.latitude,
              longitude: _taller.longitude,
              onUbicacion: (lat, lng) {
                _latitude = lat;
                _longitude = lng;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _telefono,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
              ],
              decoration: decoracionCampo('Teléfono', Icons.phone_outlined),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _anios,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: decoracionCampo(
                'Años de experiencia',
                Icons.workspace_premium_outlined,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descripcion,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: decoracionCampo(
                'Descripción del negocio',
                Icons.notes,
              ),
            ),
            const SizedBox(height: 20),
            ListenableBuilder(
              listenable: widget.controller,
              builder: (_, _) => BotonGuardar(
                texto: 'Guardar cambios',
                guardando: widget.controller.guardando,
                onPressed: _guardar,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// HORARIO DE ATENCIÓN
// ==========================================

Future<bool?> mostrarEditarHorario(
  BuildContext context,
  TailorProfileController controller,
) => _abrir<bool>(context, _HorarioSheet(controller: controller));

class _HorarioSheet extends StatefulWidget {
  final TailorProfileController controller;
  const _HorarioSheet({required this.controller});

  @override
  State<_HorarioSheet> createState() => _HorarioSheetState();
}

class _HorarioSheetState extends State<_HorarioSheet> {
  // Horas cada 30 minutos de 05:00 a 23:00
  static final _horas = [
    for (var m = 5 * 60; m <= 23 * 60; m += 30)
      '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}',
  ];

  late final Map<String, FranjaHorario> _franjas = {
    ...widget.controller.taller!.horario.franjas,
  };

  void _alternar(String dia, bool abierto) {
    setState(() {
      if (abierto) {
        _franjas[dia] = const FranjaHorario('08:00', '18:00');
      } else {
        _franjas.remove(dia);
      }
    });
  }

  /// Copia el horario del lunes a los demás días hábiles abiertos o cerrados
  void _copiarLunes() {
    final lunes = _franjas['lun'];
    if (lunes == null) return;
    setState(() {
      for (final dia in ['mar', 'mie', 'jue', 'vie', 'sab']) {
        _franjas[dia] = lunes;
      }
    });
  }

  Future<void> _guardar() async {
    for (final f in _franjas.values) {
      if (f.cierra.compareTo(f.abre) <= 0) {
        return mostrarAviso(
          context,
          'La hora de cierre debe ser después de la de apertura.',
          '',
        );
      }
    }
    final error = await widget.controller.guardarHorario(
      HorarioTaller(_franjas),
    );
    if (!mounted) return;
    if (error != null) return mostrarAviso(context, error, '');
    Navigator.pop(context, true);
  }

  Widget _selector(String valor, ValueChanged<String> onChanged) {
    return DropdownButton<String>(
      value: _horas.contains(valor) ? valor : null,
      isDense: true,
      underline: const SizedBox.shrink(),
      items: [
        for (final h in _horas) DropdownMenuItem(value: h, child: Text(h)),
      ],
      onChanged: (v) => v == null ? null : onChanged(v),
    );
  }

  @override
  Widget build(BuildContext context) {
    return HojaInferior(
      titulo: 'Horario de atención',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < HorarioTaller.dias.length; i++)
            _filaDia(HorarioTaller.dias[i], HorarioTaller.nombres[i]),
          if (_franjas['lun'] != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _copiarLunes,
                icon: const Icon(Icons.copy_all_outlined, size: 18),
                label: const Text(
                  'Usar el horario del lunes de martes a sábado',
                ),
                style: TextButton.styleFrom(foregroundColor: AppColors.verde),
              ),
            ),
          const SizedBox(height: 12),
          ListenableBuilder(
            listenable: widget.controller,
            builder: (_, _) => BotonGuardar(
              texto: 'Guardar horario',
              guardando: widget.controller.guardando,
              onPressed: _guardar,
            ),
          ),
        ],
      ),
    );
  }

  Widget _filaDia(String dia, String nombre) {
    final franja = _franjas[dia];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 92,
            child: Text(
              nombre,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Switch(
            value: franja != null,
            activeTrackColor: AppColors.verde,
            onChanged: (v) => _alternar(dia, v),
          ),
          const SizedBox(width: 6),
          if (franja == null)
            const Text('Cerrado', style: TextStyle(color: AppColors.textoGris))
          else
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  _selector(
                    franja.abre,
                    (v) => setState(
                      () => _franjas[dia] = FranjaHorario(v, franja.cierra),
                    ),
                  ),
                  const Text('a'),
                  _selector(
                    franja.cierra,
                    (v) => setState(
                      () => _franjas[dia] = FranjaHorario(franja.abre, v),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ==========================================
// SERVICIO
// ==========================================

Future<bool?> mostrarServicioSheet(
  BuildContext context,
  TailorProfileController controller, {
  ServicioTaller? existente,
}) => _abrir<bool>(
  context,
  _ServicioSheet(controller: controller, existente: existente),
);

class _ServicioSheet extends StatefulWidget {
  final TailorProfileController controller;
  final ServicioTaller? existente;
  const _ServicioSheet({required this.controller, this.existente});

  @override
  State<_ServicioSheet> createState() => _ServicioSheetState();
}

class _ServicioSheetState extends State<_ServicioSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _nombre = TextEditingController(
    text: widget.existente?.nombre ?? '',
  );
  late final _descripcion = TextEditingController(
    text: widget.existente?.descripcion ?? '',
  );
  late final _precio = TextEditingController(
    text: widget.existente?.precioDesde == null
        ? ''
        : widget.existente!.precioDesde!.round().toString(),
  );
  late final _duracion = TextEditingController(
    text: widget.existente?.duracion ?? '',
  );

  @override
  void dispose() {
    for (final c in [_nombre, _descripcion, _precio, _duracion]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    final precio = _precio.text.trim();
    final error = await widget.controller.guardarServicio(
      existente: widget.existente,
      nombre: _nombre.text,
      descripcion: _descripcion.text,
      precioDesde: precio.isEmpty ? null : parsearPrecio(precio),
      duracion: _duracion.text,
    );
    if (!mounted) return;
    if (error != null) return mostrarAviso(context, error, '');
    Navigator.pop(context, true);
  }

  Future<void> _eliminar() async {
    final servicio = widget.existente!;
    if (!await confirmarEliminar(
      context,
      'Eliminar servicio',
      '¿Eliminar "${servicio.nombre}"?',
    )) {
      return;
    }
    final error = await widget.controller.eliminarServicio(servicio);
    if (!mounted) return;
    if (error != null) return mostrarAviso(context, error, '');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return HojaInferior(
      titulo: widget.existente == null ? 'Nuevo servicio' : 'Editar servicio',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _nombre,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 60,
              decoration: decoracionCampo(
                'Servicio (ej: Trajes a medida)',
                Icons.checkroom_outlined,
              ),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Escribe el servicio' : null,
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _precio,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: decoracionCampo(
                'Precio desde (opcional)',
                Icons.payments_outlined,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _duracion,
              decoration: decoracionCampo(
                'Tiempo aproximado (ej: 15 días)',
                Icons.schedule_outlined,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descripcion,
              minLines: 2,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: decoracionCampo(
                'Descripción (opcional)',
                Icons.notes,
              ),
            ),
            const SizedBox(height: 20),
            ListenableBuilder(
              listenable: widget.controller,
              builder: (_, _) => BotonGuardar(
                texto: widget.existente == null
                    ? 'Agregar servicio'
                    : 'Guardar cambios',
                guardando: widget.controller.guardando,
                onPressed: _guardar,
              ),
            ),
            if (widget.existente != null) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _eliminar,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Eliminar servicio'),
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ==========================================
// TRABAJO DEL CATÁLOGO
// ==========================================

Future<bool?> mostrarTrabajoCatalogo(
  BuildContext context,
  TailorProfileController controller, {
  Prenda? existente,
}) => _abrir<bool>(
  context,
  _TrabajoSheet(controller: controller, existente: existente),
);

class _TrabajoSheet extends StatefulWidget {
  final TailorProfileController controller;
  final Prenda? existente;
  const _TrabajoSheet({required this.controller, this.existente});

  @override
  State<_TrabajoSheet> createState() => _TrabajoSheetState();
}

class _TrabajoSheetState extends State<_TrabajoSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _nombre = TextEditingController(
    text: widget.existente?.nombre ?? '',
  );
  late final _descripcion = TextEditingController(
    text: widget.existente?.descripcion ?? '',
  );
  XFile? _imagen;
  Uint8List? _vistaPrevia;

  @override
  void dispose() {
    _nombre.dispose();
    _descripcion.dispose();
    super.dispose();
  }

  Future<void> _elegir() async {
    final imagen = await elegirImagen();
    if (imagen == null) return;
    final bytes = await imagen.readAsBytes();
    setState(() {
      _imagen = imagen;
      _vistaPrevia = bytes;
    });
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    if (_imagen == null && widget.existente?.imagenUrl == null) {
      return mostrarAviso(context, 'Elige una foto del trabajo.', '');
    }
    final error = await widget.controller.guardarTrabajo(
      existente: widget.existente,
      nombre: _nombre.text,
      descripcion: _descripcion.text,
      imagen: _imagen,
    );
    if (!mounted) return;
    if (error != null) return mostrarAviso(context, error, '');
    Navigator.pop(context, true);
  }

  Future<void> _eliminar() async {
    final trabajo = widget.existente!;
    if (!await confirmarEliminar(
      context,
      'Eliminar trabajo',
      'Se borrará "${trabajo.nombre}" y su foto.',
    )) {
      return;
    }
    final error = await widget.controller.eliminarTrabajo(trabajo);
    if (!mounted) return;
    if (error != null) return mostrarAviso(context, error, '');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final url = widget.existente?.imagenUrl;
    final Widget foto = _vistaPrevia != null
        ? Image.memory(_vistaPrevia!, fit: BoxFit.cover)
        : url != null
        ? Image.network(url, fit: BoxFit.cover)
        : const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.add_photo_alternate_outlined,
                  size: 40,
                  color: AppColors.verde,
                ),
                SizedBox(height: 6),
                Text(
                  'Elegir foto desde archivos',
                  style: TextStyle(color: AppColors.verde),
                ),
              ],
            ),
          );

    return HojaInferior(
      titulo: widget.existente == null ? 'Nuevo trabajo' : 'Editar trabajo',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              onTap: _elegir,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  height: 200,
                  color: AppColors.verdeSuave,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      foto,
                      if (_vistaPrevia != null || url != null)
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: FilledButton.icon(
                            onPressed: _elegir,
                            icon: const Icon(
                              Icons.photo_camera_outlined,
                              size: 18,
                            ),
                            label: const Text('Cambiar foto'),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.black54,
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nombre,
              textCapitalization: TextCapitalization.sentences,
              decoration: decoracionCampo(
                'Nombre (ej: Traje de novio)',
                Icons.checkroom_outlined,
              ),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Escribe un nombre' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descripcion,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: decoracionCampo('Breve descripción', Icons.notes),
            ),
            const SizedBox(height: 20),
            ListenableBuilder(
              listenable: widget.controller,
              builder: (_, _) => BotonGuardar(
                texto: widget.existente == null
                    ? 'Agregar al catálogo'
                    : 'Guardar cambios',
                guardando: widget.controller.guardando,
                onPressed: _guardar,
              ),
            ),
            if (widget.existente != null) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _eliminar,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Eliminar del catálogo'),
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Días mínimos de anticipación para pedir una prenda. Devuelve los días
/// elegidos, o null si se cerró sin guardar.
Future<int?> mostrarEditarAnticipacion(BuildContext context, int actual) =>
    _abrir<int>(context, _AnticipacionSheet(actual: actual));

class _AnticipacionSheet extends StatefulWidget {
  final int actual;
  const _AnticipacionSheet({required this.actual});

  @override
  State<_AnticipacionSheet> createState() => _AnticipacionSheetState();
}

class _AnticipacionSheetState extends State<_AnticipacionSheet> {
  static const _rapidos = [0, 1, 2, 3, 5, 7, 10, 15];
  static const _maximo = 90;
  late int _dias = widget.actual;

  void _cambiar(int dias) => setState(() => _dias = dias.clamp(0, _maximo));

  @override
  Widget build(BuildContext context) {
    final primera = primeraFechaEntrega(_dias);
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: AppColors.borde, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Anticipación para pedidos',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textoOscuro),
            ),
            const SizedBox(height: 4),
            const Text(
              '¿Con cuántos días como mínimo necesitas que te pidan una prenda? '
              'Esos días quedan bloqueados en el calendario al elegir la fecha de entrega.',
              style: TextStyle(color: AppColors.textoGris, height: 1.4),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  tooltip: 'Un día menos',
                  onPressed: _dias > 0 ? () => _cambiar(_dias - 1) : null,
                  icon: const Icon(Icons.remove),
                ),
                SizedBox(
                  width: 120,
                  child: Column(
                    children: [
                      Text(
                        '$_dias',
                        style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, color: AppColors.verde),
                      ),
                      Text(_dias == 1 ? 'día' : 'días', style: const TextStyle(color: AppColors.textoGris)),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Un día más',
                  onPressed: _dias < _maximo ? () => _cambiar(_dias + 1) : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final d in _rapidos)
                  ChoiceChip(
                    label: Text(d == 0 ? 'Sin mínimo' : '$d ${d == 1 ? 'día' : 'días'}'),
                    selected: _dias == d,
                    showCheckmark: false,
                    selectedColor: AppColors.verde,
                    labelStyle: TextStyle(color: _dias == d ? Colors.white : AppColors.textoOscuro),
                    onSelected: (_) => _cambiar(d),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  const Icon(Icons.event_available_outlined, color: AppColors.goldDark),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _dias == 0
                          ? 'Se podrá elegir la entrega desde hoy.'
                          : 'Si te piden hoy, la entrega más cercana será el ${fechaLarga(primera)}.',
                      style: const TextStyle(color: AppColors.textoOscuro),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(context, _dias),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.verde,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text('Guardar', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}
