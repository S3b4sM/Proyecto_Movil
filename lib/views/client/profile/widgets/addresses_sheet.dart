import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/app_colors.dart';
import 'profile_ui.dart';

/// Gestión de "Mis direcciones" del cliente.
///
/// Las direcciones se guardan en los metadatos del usuario (`direcciones`) y la
/// principal se replica en `direccion` / `city` y en `profiles.city`.
class AddressesSheet {
  AddressesSheet._();

  static SupabaseClient get _supabase => Supabase.instance.client;

  static const List<(String, IconData)> _tipos = [
    ('Casa', Icons.home_outlined),
    ('Trabajo', Icons.work_outline),
    ('Otro', Icons.place_outlined),
  ];

  /// Direcciones guardadas en los metadatos del usuario
  static List<Map<String, dynamic>> leer() {
    final raw = _supabase.auth.currentUser?.userMetadata?['direcciones'];
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  static IconData _iconoTipo(String? tipo) =>
      _tipos.firstWhere((t) => t.$1 == tipo, orElse: () => _tipos.last).$2;

  /// Una sola línea con la dirección completa
  static String resumen(Map<String, dynamic> d) {
    return [
      d['direccion'],
      d['complemento'],
      d['barrio'],
      [
        d['ciudad'],
        d['departamento'],
      ].where((x) => (x ?? '').toString().trim().isNotEmpty).join(', '),
    ].where((x) => (x ?? '').toString().trim().isNotEmpty).join(' · ');
  }

  static Future<void> _guardar(List<Map<String, dynamic>> lista) async {
    // Siempre debe haber exactamente una dirección principal
    if (lista.isNotEmpty && !lista.any((d) => d['es_principal'] == true)) {
      lista.first['es_principal'] = true;
    }
    final principal = lista.where((d) => d['es_principal'] == true).firstOrNull;

    await _supabase.auth.updateUser(
      UserAttributes(
        data: {
          'direcciones': lista,
          'direccion': principal?['direccion'],
          if (principal != null) 'city': principal['ciudad'],
        },
      ),
    );

    final user = _supabase.auth.currentUser;
    final ciudad = principal?['ciudad']?.toString().trim() ?? '';
    if (user != null && ciudad.isNotEmpty) {
      try {
        await _supabase
            .from('profiles')
            .update({'city': ciudad})
            .eq('id', user.id);
      } catch (e) {
        debugPrint('No se pudo sincronizar la ciudad en profiles: $e');
      }
    }
  }

  // ==========================================
  // LISTA DE DIRECCIONES
  // ==========================================

  static Future<void> mostrar(BuildContext context, {VoidCallback? onChanged}) {
    var lista = leer();

    return ProfileUI.showSheet(
      context,
      titulo: 'Mis direcciones',
      subtitulo: 'Dónde recibes tus prendas o te recogen arreglos.',
      builder: (sheetContext, setSheet) {
        Future<void> aplicar(
          List<Map<String, dynamic>> nueva,
          String mensaje,
        ) async {
          try {
            await _guardar(nueva);
            setSheet(() => lista = nueva);
            onChanged?.call();
            if (sheetContext.mounted) ProfileUI.aviso(sheetContext, mensaje);
          } catch (e) {
            if (sheetContext.mounted) {
              ProfileUI.aviso(
                sheetContext,
                'No se pudo guardar: $e',
                error: true,
              );
            }
          }
        }

        Future<void> abrirFormulario([Map<String, dynamic>? existente]) async {
          final guardada = await formulario(
            sheetContext,
            lista,
            existente: existente,
          );
          if (guardada) {
            setSheet(() => lista = leer());
            onChanged?.call();
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: AppColors.lightGreen,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => abrirFormulario(),
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_location_alt_outlined,
                        color: AppColors.primaryGreen,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Agregar dirección',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryGreen,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (lista.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Column(
                  children: [
                    ProfileUI.iconoSuave(Icons.location_on_outlined, size: 56),
                    const SizedBox(height: 12),
                    const Text(
                      'Aún no tienes direcciones',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Agrega tu casa u oficina para coordinar entregas.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textGrey,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...lista.map(
                (d) => _tarjeta(
                  d,
                  onEditar: () => abrirFormulario(d),
                  onPrincipal: () {
                    final nueva = lista
                        .map((x) => {...x, 'es_principal': x['id'] == d['id']})
                        .toList();
                    aplicar(nueva, 'Dirección principal actualizada');
                  },
                  onEliminar: () async {
                    final ok = await ProfileUI.confirmar(
                      sheetContext,
                      titulo: 'Eliminar dirección',
                      mensaje:
                          '¿Eliminar "${d['titulo'] ?? 'esta dirección'}"?',
                      confirmar: 'Eliminar',
                    );
                    if (!ok) return;
                    final nueva = lista
                        .where((x) => x['id'] != d['id'])
                        .toList();
                    await aplicar(nueva, 'Dirección eliminada');
                  },
                ),
              ),
          ],
        );
      },
    );
  }

  static Widget _tarjeta(
    Map<String, dynamic> d, {
    required VoidCallback onEditar,
    required VoidCallback onPrincipal,
    required VoidCallback onEliminar,
  }) {
    final principal = d['es_principal'] == true;
    final recibe = d['recibe']?.toString() ?? '';
    final telefono = d['telefono']?.toString() ?? '';
    final notas = d['notas']?.toString() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: principal
              ? AppColors.primaryGreen.withValues(alpha: 0.5)
              : AppColors.borderColor,
          width: principal ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onEditar,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ProfileUI.iconoSuave(
                    _iconoTipo(d['tipo']?.toString()),
                    size: 42,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                (d['titulo'] ?? 'Dirección').toString(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textDark,
                                ),
                              ),
                            ),
                            if (principal) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryGreen,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Text(
                                  'Principal',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          resumen(d),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textGrey,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(
                      Icons.more_vert,
                      color: AppColors.textGrey,
                    ),
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    onSelected: (v) {
                      if (v == 'editar') onEditar();
                      if (v == 'principal') onPrincipal();
                      if (v == 'eliminar') onEliminar();
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'editar',
                        child: Text('Editar'),
                      ),
                      if (!principal)
                        const PopupMenuItem(
                          value: 'principal',
                          child: Text('Usar como principal'),
                        ),
                      const PopupMenuItem(
                        value: 'eliminar',
                        child: Text(
                          'Eliminar',
                          style: TextStyle(color: AppColors.danger),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (recibe.isNotEmpty ||
                  telefono.isNotEmpty ||
                  notas.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.bgColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (recibe.isNotEmpty || telefono.isNotEmpty)
                        _detalle(
                          Icons.person_outline,
                          [
                            recibe,
                            telefono,
                          ].where((x) => x.isNotEmpty).join(' · '),
                        ),
                      if (notas.isNotEmpty) _detalle(Icons.info_outline, notas),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static Widget _detalle(IconData icono, String texto) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 14, color: AppColors.textGrey),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(fontSize: 12, color: AppColors.textDark),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // FORMULARIO CREAR / EDITAR
  // ==========================================

  static Future<bool> formulario(
    BuildContext context,
    List<Map<String, dynamic>> lista, {
    Map<String, dynamic>? existente,
  }) async {
    final esEdicion = existente != null;
    String texto(String k) => existente?[k]?.toString() ?? '';
    final ciudadPerfil =
        _supabase.auth.currentUser?.userMetadata?['city']?.toString() ?? '';

    final formKey = GlobalKey<FormState>();
    var tipo =
        existente?['tipo']?.toString() ??
        (_tipos.any((t) => t.$1 == texto('titulo'))
            ? texto('titulo')
            : (esEdicion ? 'Otro' : 'Casa'));
    final tituloCtrl = TextEditingController(
      text: esEdicion ? texto('titulo') : 'Casa',
    );
    final dirCtrl = TextEditingController(text: texto('direccion'));
    final compCtrl = TextEditingController(text: texto('complemento'));
    final barrioCtrl = TextEditingController(text: texto('barrio'));
    final ciudadCtrl = TextEditingController(
      text: esEdicion ? texto('ciudad') : ciudadPerfil,
    );
    final deptoCtrl = TextEditingController(text: texto('departamento'));
    final recibeCtrl = TextEditingController(text: texto('recibe'));
    final telCtrl = TextEditingController(text: texto('telefono'));
    final notasCtrl = TextEditingController(text: texto('notas'));
    var principal = esEdicion
        ? existente['es_principal'] == true
        : lista.isEmpty;
    var guardando = false;
    var guardada = false;

    String? requerido(String? v, String msg) =>
        (v == null || v.trim().isEmpty) ? msg : null;
    Widget espacio() => const SizedBox(height: 12);
    Widget subtitulo(String t) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Text(
        t,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.bold,
          color: AppColors.textDark,
        ),
      ),
    );

    await ProfileUI.showSheet(
      context,
      titulo: esEdicion ? 'Editar dirección' : 'Nueva dirección',
      subtitulo: 'Entre más detalle, más fácil es la entrega.',
      builder: (sheetContext, setSheet) {
        return Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                children: _tipos.map((t) {
                  final activo = tipo == t.$1;
                  return ChoiceChip(
                    avatar: Icon(
                      t.$2,
                      size: 17,
                      color: activo ? Colors.white : AppColors.primaryGreen,
                    ),
                    label: Text(t.$1),
                    selected: activo,
                    showCheckmark: false,
                    selectedColor: AppColors.primaryGreen,
                    backgroundColor: AppColors.bgColor,
                    side: BorderSide(
                      color: activo
                          ? AppColors.primaryGreen
                          : AppColors.borderColor,
                    ),
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: activo ? Colors.white : AppColors.textDark,
                    ),
                    onSelected: (_) => setSheet(() {
                      // Si el nombre era el del tipo anterior, se actualiza con el nuevo
                      if (_tipos.any((x) => x.$1 == tituloCtrl.text) ||
                          tituloCtrl.text.isEmpty) {
                        tituloCtrl.text = t.$1 == 'Otro' ? '' : t.$1;
                      }
                      tipo = t.$1;
                    }),
                  );
                }).toList(),
              ),
              espacio(),
              TextFormField(
                controller: tituloCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: ProfileUI.input(
                  'Nombre de la dirección',
                  hint: 'Ej: Casa de mis padres',
                  icono: Icons.label_outline,
                ),
                validator: (v) => requerido(v, 'Ponle un nombre'),
              ),
              subtitulo('Ubicación'),
              TextFormField(
                controller: dirCtrl,
                decoration: ProfileUI.input(
                  'Dirección',
                  hint: 'Ej: Calle 100 # 15-20',
                  icono: Icons.signpost_outlined,
                ),
                validator: (v) => requerido(v, 'Escribe la dirección'),
              ),
              espacio(),
              TextFormField(
                controller: compCtrl,
                decoration: ProfileUI.input(
                  'Apto, torre, interior (opcional)',
                  hint: 'Ej: Torre 2, Apto 402',
                  icono: Icons.apartment_outlined,
                ),
              ),
              espacio(),
              TextFormField(
                controller: barrioCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: ProfileUI.input(
                  'Barrio',
                  hint: 'Ej: Chicó Norte',
                  icono: Icons.map_outlined,
                ),
              ),
              espacio(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: ciudadCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: ProfileUI.input('Ciudad', hint: 'Ej: Bogotá'),
                      validator: (v) => requerido(v, 'Requerida'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: deptoCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: ProfileUI.input(
                        'Departamento',
                        hint: 'Ej: Cundinamarca',
                      ),
                    ),
                  ),
                ],
              ),
              subtitulo('Entrega'),
              TextFormField(
                controller: recibeCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: ProfileUI.input(
                  'Quién recibe (opcional)',
                  hint: 'Ej: Portería o tu nombre',
                  icono: Icons.person_outline,
                ),
              ),
              espacio(),
              TextFormField(
                controller: telCtrl,
                keyboardType: TextInputType.phone,
                decoration: ProfileUI.input(
                  'Teléfono de contacto (opcional)',
                  hint: 'Ej: 300 123 4567',
                  icono: Icons.phone_outlined,
                ),
                validator: (v) {
                  final digitos = (v ?? '').replaceAll(RegExp(r'\D'), '');
                  if (digitos.isEmpty) return null;
                  return digitos.length < 7 ? 'Teléfono incompleto' : null;
                },
              ),
              espacio(),
              TextFormField(
                controller: notasCtrl,
                minLines: 2,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: ProfileUI.input(
                  'Indicaciones (opcional)',
                  hint: 'Ej: Dejar en portería, timbre 402, llamar antes',
                ),
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: principal,
                activeTrackColor: AppColors.primaryGreen,
                // La única dirección siempre es la principal
                onChanged: lista.isEmpty || (esEdicion && lista.length == 1)
                    ? null
                    : (v) => setSheet(() => principal = v),
                title: const Text(
                  'Dirección principal',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark,
                  ),
                ),
                subtitle: const Text(
                  'Se usará por defecto en tus pedidos',
                  style: TextStyle(fontSize: 12, color: AppColors.textGrey),
                ),
              ),
            ],
          ),
        );
      },
      pie: (sheetContext, setSheet) => ProfileUI.botonPrincipal(
        texto: esEdicion ? 'Guardar cambios' : 'Guardar dirección',
        icono: Icons.check,
        cargando: guardando,
        onPressed: () async {
          if (!formKey.currentState!.validate()) return;
          setSheet(() => guardando = true);

          final id =
              existente?['id']?.toString() ??
              DateTime.now().millisecondsSinceEpoch.toString();
          final direccion = <String, dynamic>{
            'id': id,
            'tipo': tipo,
            'titulo': tituloCtrl.text.trim(),
            'direccion': dirCtrl.text.trim(),
            'complemento': compCtrl.text.trim(),
            'barrio': barrioCtrl.text.trim(),
            'ciudad': ciudadCtrl.text.trim(),
            'departamento': deptoCtrl.text.trim(),
            'recibe': recibeCtrl.text.trim(),
            'telefono': telCtrl.text.trim(),
            'notas': notasCtrl.text.trim(),
            'es_principal': principal,
          };

          final nueva = lista.map((d) {
            final copia = Map<String, dynamic>.from(d);
            if (principal) copia['es_principal'] = false;
            return copia;
          }).toList();
          final idx = nueva.indexWhere((d) => d['id']?.toString() == id);
          if (idx >= 0) {
            nueva[idx] = direccion;
          } else {
            nueva.add(direccion);
          }

          try {
            await _guardar(nueva);
            guardada = true;
            if (sheetContext.mounted) Navigator.pop(sheetContext);
            if (context.mounted) {
              ProfileUI.aviso(
                context,
                esEdicion ? 'Dirección actualizada' : 'Dirección guardada',
              );
            }
          } catch (e) {
            setSheet(() => guardando = false);
            if (context.mounted) {
              ProfileUI.aviso(context, 'No se pudo guardar: $e', error: true);
            }
          }
        },
      ),
    );

    // Se liberan cuando termina la animación de cierre de la hoja
    Future.delayed(const Duration(milliseconds: 400), () {
      for (final c in [
        tituloCtrl,
        dirCtrl,
        compCtrl,
        barrioCtrl,
        ciudadCtrl,
        deptoCtrl,
        recibeCtrl,
        telCtrl,
        notasCtrl,
      ]) {
        c.dispose();
      }
    });
    return guardada;
  }
}
