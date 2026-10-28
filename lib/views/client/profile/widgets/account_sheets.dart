import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/app_colors.dart';
import '../../../../core/app_error.dart';
import '../../../../core/catalogo_medidas.dart';
import 'profile_ui.dart';

/// Hojas de cuenta del perfil: datos personales, contraseña y centro de ayuda.
class AccountSheets {
  AccountSheets._();

  static SupabaseClient get _supabase => Supabase.instance.client;

  static String capitalizar(String input) => input
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .map((w) => '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
      .join(' ');

  // ==========================================
  // DATOS PERSONALES
  // ==========================================

  /// Edita nombre, teléfono y ciudad en `profiles` y en los metadatos del usuario.
  /// Devuelve true si se guardaron cambios.
  static Future<bool> editarDatos(
    BuildContext context, {
    required String nombre,
    required String telefono,
    required String ciudad,
    required String email,
  }) async {
    final formKey = GlobalKey<FormState>();
    final nombreCtrl = TextEditingController(text: nombre);
    final telCtrl = TextEditingController(text: telefono);
    final ciudadCtrl = TextEditingController(text: ciudad);
    var guardando = false;
    var guardado = false;

    // Solo se puede guardar cuando algún campo cambió
    bool hayCambios() =>
        nombreCtrl.text.trim() != nombre.trim() ||
        telCtrl.text.trim() != telefono.trim() ||
        ciudadCtrl.text.trim() != ciudad.trim();

    await ProfileUI.showSheet(
      context,
      titulo: 'Datos personales',
      builder: (sheetContext, setSheet) => Form(
        key: formKey,
        child: Column(
          children: [
            TextFormField(
              controller: nombreCtrl,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => setSheet(() {}),
              decoration: ProfileUI.input(
                'Nombre completo',
                icono: Icons.person_outline,
              ),
              // Opcional: si se escribe, que no sea una sola letra
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isNotEmpty && t.length < 2) return 'Nombre muy corto';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: telCtrl,
              onChanged: (_) => setSheet(() {}),
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
              ],
              decoration: ProfileUI.input(
                'Teléfono',
                hint: 'Ej: +57 300 123 4567',
                icono: Icons.phone_outlined,
              ),
              validator: (v) {
                final digitos = (v ?? '').replaceAll(RegExp(r'\D'), '');
                if (digitos.isEmpty) return null;
                return digitos.length < 7 ? 'Teléfono incompleto' : null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: ciudadCtrl,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => setSheet(() {}),
              decoration: ProfileUI.input(
                'Ciudad',
                hint: 'Ej: Bogotá',
                icono: Icons.location_city_outlined,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: email,
              enabled: false,
              decoration:
                  ProfileUI.input(
                    'Correo electrónico',
                    icono: Icons.email_outlined,
                  ).copyWith(
                    helperText:
                        'El correo está vinculado a tu inicio de sesión.',
                  ),
            ),
          ],
        ),
      ),
      pie: (sheetContext, setSheet) => ProfileUI.botonPrincipal(
        texto: hayCambios() ? 'Guardar cambios' : 'Sin cambios',
        icono: Icons.check,
        cargando: guardando,
        onPressed: !hayCambios()
            ? null
            : () async {
                if (!formKey.currentState!.validate()) return;
                final user = _supabase.auth.currentUser;
                if (user == null) return;
                setSheet(() => guardando = true);

                final nuevoNombre = capitalizar(nombreCtrl.text);
                final nuevoTel = telCtrl.text.trim();
                final nuevaCiudad = ciudadCtrl.text.trim();

                try {
                  // Los campos vacíos se guardan como null (sin dato)
                  final filas = await _supabase
                      .from('profiles')
                      .update({
                        'full_name': nuevoNombre,
                        'phone': nuevoTel.isEmpty ? null : nuevoTel,
                        'city': nuevaCiudad.isEmpty ? null : nuevaCiudad,
                      })
                      .eq('id', user.id)
                      .select('id');
                  if ((filas as List).isEmpty) {
                    throw Exception(
                      'No se encontró tu perfil en la base de datos.',
                    );
                  }
                  await _supabase.auth.updateUser(
                    UserAttributes(
                      data: {
                        'full_name': nuevoNombre,
                        'phone': nuevoTel.isEmpty ? null : nuevoTel,
                        'city': nuevaCiudad.isEmpty ? null : nuevaCiudad,
                      },
                    ),
                  );
                  guardado = true;
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                  if (context.mounted) {
                    ProfileUI.aviso(context, 'Datos actualizados');
                  }
                } catch (e) {
                  setSheet(() => guardando = false);
                  if (context.mounted) {
                    ProfileUI.aviso(
                      context,
                      'No se pudo guardar: ${mensajeDeError(e)}',
                      error: true,
                    );
                  }
                }
              },
      ),
    );

    _liberar([nombreCtrl, telCtrl, ciudadCtrl]);
    return guardado;
  }

  // ==========================================
  // CAMBIAR CONTRASEÑA
  // ==========================================

  static Future<void> cambiarContrasena(BuildContext context) async {
    final formKey = GlobalKey<FormState>();
    final nuevaCtrl = TextEditingController();
    final confirmarCtrl = TextEditingController();
    var visible = false;
    var guardando = false;

    await ProfileUI.showSheet(
      context,
      titulo: 'Cambiar contraseña',
      subtitulo: 'Usa al menos 8 caracteres, con letras y números.',
      builder: (sheetContext, setSheet) {
        final ojo = IconButton(
          icon: Icon(
            visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
            color: AppColors.textGrey,
            size: 20,
          ),
          onPressed: () => setSheet(() => visible = !visible),
        );
        return Form(
          key: formKey,
          child: Column(
            children: [
              TextFormField(
                controller: nuevaCtrl,
                obscureText: !visible,
                decoration: ProfileUI.input(
                  'Nueva contraseña',
                  icono: Icons.lock_outline,
                ).copyWith(suffixIcon: ojo),
                validator: (v) {
                  final t = v ?? '';
                  if (t.length < 8) return 'Mínimo 8 caracteres';
                  if (!RegExp(r'[A-Za-z]').hasMatch(t) ||
                      !RegExp(r'\d').hasMatch(t)) {
                    return 'Incluye letras y números';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: confirmarCtrl,
                obscureText: !visible,
                decoration: ProfileUI.input(
                  'Confirmar contraseña',
                  icono: Icons.lock_reset_outlined,
                ),
                validator: (v) =>
                    v != nuevaCtrl.text ? 'Las contraseñas no coinciden' : null,
              ),
            ],
          ),
        );
      },
      pie: (sheetContext, setSheet) => ProfileUI.botonPrincipal(
        texto: 'Actualizar contraseña',
        icono: Icons.check,
        cargando: guardando,
        onPressed: () async {
          if (!formKey.currentState!.validate()) return;
          setSheet(() => guardando = true);
          try {
            await _supabase.auth.updateUser(
              UserAttributes(password: nuevaCtrl.text),
            );
            if (sheetContext.mounted) Navigator.pop(sheetContext);
            if (context.mounted) {
              ProfileUI.aviso(context, 'Contraseña actualizada');
            }
          } on AuthException catch (e) {
            setSheet(() => guardando = false);
            if (context.mounted) {
              ProfileUI.aviso(context, e.message, error: true);
            }
          } catch (e) {
            setSheet(() => guardando = false);
            if (context.mounted) {
              ProfileUI.aviso(
                context,
                'No se pudo actualizar: $e',
                error: true,
              );
            }
          }
        },
      ),
    );

    _liberar([nuevaCtrl, confirmarCtrl]);
  }

  // ==========================================
  // CENTRO DE AYUDA
  // ==========================================

  static const List<(String, String)> _preguntas = [
    (
      '¿Cuánto tarda la confección de una prenda?',
      'Depende del taller y la prenda: un arreglo toma de 1 a 3 días, una camisa a medida cerca de una semana y un traje entre 2 y 3 semanas. Ves la fecha estimada en cada pedido.',
    ),
    (
      '¿Cómo comparto mis medidas con el sastre?',
      'Guárdalas en Perfil › Mis medidas y luego, en el chat con tu taller, toca ＋ › Mis medidas para enviar la ficha.',
    ),
    (
      '¿Puedo pedir ajustes después de la entrega?',
      'Sí. Escríbele al taller desde el chat; la mayoría incluye una prueba y ajustes menores sin costo.',
    ),
    (
      '¿Cómo se paga un pedido?',
      'Lo usual es abonar el 50% al iniciar y el resto al recibir. Cada taller confirma el valor por el chat antes de empezar.',
    ),
  ];

  static Future<void> ayuda(BuildContext context) {
    return ProfileUI.showSheet(
      context,
      titulo: 'Centro de ayuda',
      subtitulo: 'Respuestas rápidas y contacto con el equipo de Modistapp.',
      builder: (sheetContext, setSheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _opcionAyuda(
            Icons.email_outlined,
            'Escríbenos',
            'soporte@modistapp.com · Toca para copiar',
            onTap: () {
              Clipboard.setData(
                const ClipboardData(text: 'soporte@modistapp.com'),
              );
              ProfileUI.aviso(sheetContext, 'Correo copiado');
            },
          ),
          const SizedBox(height: 10),
          _opcionAyuda(
            Icons.menu_book_outlined,
            'Guía para tomar medidas',
            'Cómo medirte en casa con una cinta métrica',
            color: AppColors.goldDark,
            onTap: () => guiaMedidas(sheetContext),
          ),
          const SizedBox(height: 20),
          const Text(
            'Preguntas frecuentes',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 6),
          ..._preguntas.map(
            (p) => Theme(
              data: Theme.of(sheetContext)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 12),
                iconColor: AppColors.primaryGreen,
                collapsedIconColor: AppColors.textGrey,
                title: Text(
                  p.$1,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark,
                  ),
                ),
                children: [
                  Text(
                    p.$2,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textGrey,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _opcionAyuda(
    IconData icono,
    String titulo,
    String detalle, {
    Color color = AppColors.primaryGreen,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.bgColor,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              ProfileUI.iconoSuave(icono, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detalle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textGrey,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textGrey),
            ],
          ),
        ),
      ),
    );
  }

  /// Guía con la forma de tomar cada medida del catálogo
  static Future<void> guiaMedidas(BuildContext context) {
    var genero = MeasuresCatalog.dama;
    return ProfileUI.showSheet(
      context,
      titulo: 'Cómo tomar tus medidas',
      subtitulo: 'Usa cinta métrica flexible, sin apretar, sobre ropa ligera.',
      builder: (sheetContext, setSheet) => Column(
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
          ...MeasuresCatalog.secciones(genero).map(
            (s) => Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(s.icono, size: 18, color: AppColors.primaryGreen),
                      const SizedBox(width: 8),
                      Text(
                        s.titulo,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.textDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...s.medidas.map(
                    (m) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${m.etiqueta}: ',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.textDark,
                              ),
                            ),
                            TextSpan(
                              text: m.ayuda,
                              style: const TextStyle(color: AppColors.textGrey),
                            ),
                          ],
                        ),
                        style: const TextStyle(fontSize: 13, height: 1.4),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Libera los controladores cuando termina la animación de cierre de la hoja
  static void _liberar(List<TextEditingController> ctrls) {
    Future.delayed(const Duration(milliseconds: 400), () {
      for (final c in ctrls) {
        c.dispose();
      }
    });
  }
}
