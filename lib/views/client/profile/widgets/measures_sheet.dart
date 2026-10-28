import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/app_colors.dart';
import '../../../../core/app_error.dart';
import '../../widgets/order_detail_sheet.dart';
import 'measures_catalog.dart';
import 'profile_ui.dart';

/// Gestión completa de "Mis medidas" (CRUD en la tabla `medidas_perfil`,
/// ver supabase/migrations/20261028120000_medidas_perfil.sql).
class MeasuresSheet {
  MeasuresSheet._();

  static SupabaseClient get _supabase => Supabase.instance.client;

  static const String _tabla = 'medidas_perfil';

  /// Fichas del cliente actual, de la más reciente a la más antigua
  static Future<List<Map<String, dynamic>>> cargar() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return [];
    final res = await _supabase
        .from(_tabla)
        .select('id, nombre, genero, datos, notas, created_at, updated_at')
        .eq('perfil_id', user.id)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(res as List);
  }

  static Map<String, dynamic> _datos(Map<String, dynamic> ficha) =>
      MeasuresCatalog.datosDeFila(ficha);

  static String _mensajeError(Object e) {
    if (e is PostgrestException &&
        (e.code == '42P01' ||
            e.code == 'PGRST205' ||
            e.message.contains(_tabla))) {
      return 'Falta crear la tabla "$_tabla" en Supabase.';
    }
    return mensajeDeError(e);
  }

  static String _fecha(dynamic iso) {
    final f = DateTime.tryParse(iso?.toString() ?? '');
    return f == null ? '' : OrderUtils.formatearFecha(f.toLocal());
  }

  // ==========================================
  // LISTA DE FICHAS
  // ==========================================

  /// Muestra las fichas del cliente. [onChanged] se llama tras crear, editar o eliminar.
  static Future<void> mostrar(BuildContext context, {VoidCallback? onChanged}) {
    var fichas = cargar();

    return ProfileUI.showSheet(
      context,
      titulo: 'Mis medidas',
      subtitulo: 'Fichas para que tu sastre confeccione con precisión.',
      builder: (sheetContext, setSheet) {
        Future<void> recargar() async {
          setSheet(() => fichas = cargar());
          onChanged?.call();
        }

        return FutureBuilder<List<Map<String, dynamic>>>(
          future: fichas,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(40),
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primaryGreen,
                  ),
                ),
              );
            }
            if (snap.hasError) {
              return _mensaje(
                Icons.cloud_off_outlined,
                'No pudimos cargar tus medidas',
                _mensajeError(snap.error!),
                accion: TextButton(
                  onPressed: recargar,
                  child: const Text('Reintentar'),
                ),
              );
            }

            final lista = snap.data ?? [];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _botonNueva(() async {
                  if (await formulario(sheetContext)) await recargar();
                }),
                const SizedBox(height: 14),
                if (lista.isEmpty)
                  _mensaje(
                    Icons.straighten,
                    'Aún no tienes fichas',
                    'Crea una ficha de dama o caballero con todas tus medidas.',
                  )
                else
                  ...lista.map(
                    (f) => _tarjetaFicha(
                      sheetContext,
                      f,
                      onEditar: () async {
                        if (await formulario(sheetContext, existente: f)) {
                          await recargar();
                        }
                      },
                      onEliminar: () async {
                        if (await _eliminar(sheetContext, f)) await recargar();
                      },
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  static Widget _botonNueva(VoidCallback onTap) {
    return Material(
      color: AppColors.lightGreen,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_circle_outline, color: AppColors.primaryGreen),
              SizedBox(width: 8),
              Text(
                'Nueva ficha de medidas',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryGreen,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _mensaje(
    IconData icono,
    String titulo,
    String detalle, {
    Widget? accion,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          ProfileUI.iconoSuave(icono, size: 56),
          const SizedBox(height: 12),
          Text(
            titulo,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            detalle,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: AppColors.textGrey),
          ),
          ?accion,
        ],
      ),
    );
  }

  static Widget _tarjetaFicha(
    BuildContext context,
    Map<String, dynamic> ficha, {
    required VoidCallback onEditar,
    required VoidCallback onEliminar,
  }) {
    final datos = _datos(ficha);
    final genero = MeasuresCatalog.generoDe(datos);
    final esDama = genero == MeasuresCatalog.dama;
    final valores = MeasuresCatalog.valores(datos);
    final total = MeasuresCatalog.campos(genero).length;
    final nombre =
        (datos['nombre_ficha'] ?? datos['nombre'] ?? 'Ficha de medidas')
            .toString();
    final notas = datos['notas']?.toString() ?? '';
    final visibles = valores.entries.take(6).toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderColor),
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
                    esDama ? Icons.woman : Icons.man,
                    color: esDama
                        ? const Color(0xFFBE185D)
                        : const Color(0xFF1E40AF),
                    size: 42,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${esDama ? 'Dama' : 'Caballero'} · ${valores.length} de $total medidas'
                          '${_fecha(ficha['updated_at'] ?? ficha['created_at']).isEmpty ? '' : ' · ${_fecha(ficha['updated_at'] ?? ficha['created_at'])}'}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textGrey,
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
                    onSelected: (v) =>
                        v == 'editar' ? onEditar() : onEliminar(),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'editar', child: Text('Editar')),
                      PopupMenuItem(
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
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: total == 0 ? 0 : valores.length / total,
                  minHeight: 4,
                  backgroundColor: AppColors.mutedBg,
                  valueColor: const AlwaysStoppedAnimation(
                    AppColors.accentGreen,
                  ),
                ),
              ),
              if (visibles.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ...visibles.map((e) => _chip(e.key, e.value)),
                    if (valores.length > visibles.length)
                      _chip(
                        '+${valores.length - visibles.length}',
                        'más',
                        resaltado: true,
                      ),
                  ],
                ),
              ],
              if (notas.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.sticky_note_2_outlined,
                      size: 15,
                      color: AppColors.textGrey,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        notas,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textGrey,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static Widget _chip(String etiqueta, String valor, {bool resaltado = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: resaltado ? AppColors.lightGreen : AppColors.bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$etiqueta ',
              style: const TextStyle(color: AppColors.textGrey),
            ),
            TextSpan(
              text: valor,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
          ],
        ),
        style: const TextStyle(fontSize: 11.5),
      ),
    );
  }

  static Future<bool> _eliminar(
    BuildContext context,
    Map<String, dynamic> ficha,
  ) async {
    final nombre = (_datos(ficha)['nombre_ficha'] ?? 'esta ficha').toString();
    final ok = await ProfileUI.confirmar(
      context,
      titulo: 'Eliminar ficha',
      mensaje:
          '¿Seguro que quieres eliminar "$nombre"? Esta acción no se puede deshacer.',
      confirmar: 'Eliminar',
    );
    if (!ok) return false;

    try {
      final user = _supabase.auth.currentUser!;
      await _supabase
          .from(_tabla)
          .delete()
          .eq('id', ficha['id'])
          .eq('perfil_id', user.id);
      if (context.mounted) ProfileUI.aviso(context, 'Ficha eliminada');
      return true;
    } catch (e) {
      if (context.mounted) {
        ProfileUI.aviso(
          context,
          'No se pudo eliminar: ${_mensajeError(e)}',
          error: true,
        );
      }
      return false;
    }
  }

  // ==========================================
  // FORMULARIO CREAR / EDITAR
  // ==========================================

  /// Formulario de ficha. Devuelve true si se guardó.
  static Future<bool> formulario(
    BuildContext context, {
    Map<String, dynamic>? existente,
  }) async {
    final datos = existente == null ? <String, dynamic>{} : _datos(existente);
    final esEdicion = existente != null;
    var genero = esEdicion
        ? MeasuresCatalog.generoDe(datos)
        : MeasuresCatalog.dama;

    // Fichas antiguas de dama guardaban el busto como "pecho"
    if (genero == MeasuresCatalog.dama &&
        datos['busto'] == null &&
        datos['pecho'] != null) {
      datos['busto'] = datos['pecho'];
    }

    final formKey = GlobalKey<FormState>();
    final nombreCtrl = TextEditingController(
      text: (datos['nombre_ficha'] ?? datos['nombre'] ?? '').toString(),
    );
    final notasCtrl = TextEditingController(
      text: datos['notas']?.toString() ?? '',
    );
    // Un controlador por clave de ambos catálogos: al cambiar de género se conservan las comunes
    final ctrls = <String, TextEditingController>{
      for (final m in [
        ...MeasuresCatalog.campos(MeasuresCatalog.dama),
        ...MeasuresCatalog.campos(MeasuresCatalog.caballero),
      ])
        m.clave: TextEditingController(
          text: MeasuresCatalog.normalizar(m, datos[m.clave]),
        ),
    };
    var mostrarGuia = false;
    var guardando = false;
    var guardado = false;

    int completas() =>
        MeasuresCatalog.campos(genero)
            .where((m) => ctrls[m.clave]!.text.trim().isNotEmpty)
            .length;

    await ProfileUI.showSheet(
      context,
      titulo: esEdicion ? 'Editar ficha' : 'Nueva ficha',
      subtitulo: 'Medidas en centímetros y estatura en metros. Llena solo las que quieras.',
      builder: (sheetContext, setSheet) {
        final total = MeasuresCatalog.campos(genero).length;
        final hechas = completas();

        return Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProfileUI.segmento<String>(
                opciones: const [
                  (MeasuresCatalog.dama, 'Dama', Icons.woman),
                  (MeasuresCatalog.caballero, 'Caballero', Icons.man),
                ],
                valor: genero,
                onChanged: (g) => setSheet(() => genero = g),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: nombreCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: ProfileUI.input(
                  'Nombre de la ficha (opcional)',
                  hint: 'Ej: Mis medidas, Traje de boda',
                  icono: Icons.label_outline,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(
                    '$hechas de $total medidas',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textDark,
                    ),
                  ),
                  const Spacer(),
                  const Text(
                    'Cómo medir',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textGrey),
                  ),
                  Transform.scale(
                    scale: 0.8,
                    child: Switch(
                      value: mostrarGuia,
                      activeTrackColor: AppColors.primaryGreen,
                      onChanged: (v) => setSheet(() => mostrarGuia = v),
                    ),
                  ),
                ],
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: total == 0 ? 0 : hechas / total,
                  minHeight: 5,
                  backgroundColor: AppColors.mutedBg,
                  valueColor: const AlwaysStoppedAnimation(
                    AppColors.accentGreen,
                  ),
                ),
              ),
              ...MeasuresCatalog.secciones(genero).map(
                (s) => _seccion(
                  s,
                  ctrls,
                  mostrarGuia: mostrarGuia,
                  onChanged: () => setSheet(() {}),
                ),
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: notasCtrl,
                maxLines: 3,
                minLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: ProfileUI.input(
                  'Notas para el sastre (opcional)',
                  hint: 'Ej: Prefiero un corte entallado, hombro caído…',
                ),
              ),
            ],
          ),
        );
      },
      pie: (sheetContext, setSheet) => ProfileUI.botonPrincipal(
        texto: esEdicion ? 'Guardar cambios' : 'Guardar ficha',
        icono: Icons.check,
        cargando: guardando,
        onPressed: () async {
          if (!formKey.currentState!.validate()) return;
          final user = _supabase.auth.currentUser;
          if (user == null) return;

          // Basta con una medida; los campos vacíos no se guardan
          final medidas = <String, String>{
            for (final m in MeasuresCatalog.campos(genero))
              if (ctrls[m.clave]!.text.trim().isNotEmpty)
                m.clave: ctrls[m.clave]!.text.trim().replaceAll(',', '.'),
          };
          if (medidas.isEmpty) {
            ProfileUI.aviso(
              sheetContext,
              'Escribe al menos una medida para guardar la ficha.',
              error: true,
            );
            return;
          }
          setSheet(() => guardando = true);

          final nombre = nombreCtrl.text.trim();
          final notas = notasCtrl.text.trim();
          final fila = <String, dynamic>{
            'nombre': nombre.isNotEmpty
                ? nombre
                : genero == MeasuresCatalog.dama
                ? 'Medidas de dama'
                : 'Medidas de caballero',
            'genero': genero,
            'datos': medidas,
            'notas': notas.isEmpty ? null : notas,
          };

          try {
            if (esEdicion) {
              final filas = await _supabase
                  .from(_tabla)
                  .update(fila)
                  .eq('id', existente['id'])
                  .eq('perfil_id', user.id)
                  .select('id');
              if ((filas as List).isEmpty) {
                throw Exception('No se encontró la ficha para actualizarla.');
              }
            } else {
              await _supabase.from(_tabla).insert({
                ...fila,
                'perfil_id': user.id,
              });
            }
            guardado = true;
            if (sheetContext.mounted) Navigator.pop(sheetContext);
            if (context.mounted) {
              ProfileUI.aviso(
                context,
                esEdicion ? 'Ficha actualizada' : 'Ficha guardada',
              );
            }
          } catch (e) {
            setSheet(() => guardando = false);
            if (context.mounted) {
              ProfileUI.aviso(
                context,
                'No se pudo guardar: ${_mensajeError(e)}',
                error: true,
              );
            }
          }
        },
      ),
    );

    // Se liberan cuando termina la animación de cierre de la hoja
    Future.delayed(const Duration(milliseconds: 400), () {
      for (final c in [nombreCtrl, notasCtrl, ...ctrls.values]) {
        c.dispose();
      }
    });
    return guardado;
  }

  static Widget _seccion(
    SeccionMedidas seccion,
    Map<String, TextEditingController> ctrls, {
    required bool mostrarGuia,
    required VoidCallback onChanged,
  }) {
    final hechas = seccion.medidas
        .where((m) => ctrls[m.clave]!.text.trim().isNotEmpty)
        .length;

    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(seccion.icono, size: 18, color: AppColors.primaryGreen),
              const SizedBox(width: 8),
              Text(
                seccion.titulo,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
              const Spacer(),
              Text(
                '$hechas/${seccion.medidas.length}',
                style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final ancho = (constraints.maxWidth - 10) / 2;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: seccion.medidas.map((m) {
                  return SizedBox(
                    width: ancho,
                    child: TextFormField(
                      controller: ctrls[m.clave],
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                      onChanged: (_) => onChanged(),
                      decoration:
                          ProfileUI.input(
                            m.etiqueta,
                            hint: m.enMetros ? 'Ej: 1.65' : null,
                            sufijo: m.unidad,
                          ).copyWith(
                            helperText: mostrarGuia ? m.ayuda : null,
                            helperMaxLines: 4,
                            helperStyle: const TextStyle(
                              fontSize: 10.5,
                              color: AppColors.textGrey,
                              height: 1.3,
                            ),
                          ),
                      validator: (v) {
                        final t = v?.trim().replaceAll(',', '.') ?? '';
                        if (t.isEmpty) return null;
                        final n = double.tryParse(t);
                        if (n == null) return 'Número no válido';
                        if (n < m.minimo || n > m.maximo) {
                          return m.enMetros
                              ? 'Entre ${m.minimo} y ${m.maximo} m'
                              : 'Entre ${m.minimo.toInt()} y ${m.maximo.toInt()} cm';
                        }
                        return null;
                      },
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
