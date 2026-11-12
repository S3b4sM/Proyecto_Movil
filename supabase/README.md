# Base de datos (Supabase)

Proyecto: `xjnmqopvditzsyrihcyn`

## Montar la base de datos desde cero

1. Supabase Dashboard -> **SQL Editor** -> nueva consulta.
2. Ejecutar, en este orden y una sola vez cada una, las migraciones de
   `migrations/` (pegar el archivo completo y pulsar **Run**):
   1. [`20261026120000_esquema_inicial.sql`](migrations/20261026120000_esquema_inicial.sql): tablas principales, RLS y storage.
   2. [`20261027090000_chat.sql`](migrations/20261027090000_chat.sql): chat taller–cliente con tiempo real.
   3. [`20261028090000_perfil_y_catalogo.sql`](migrations/20261028090000_perfil_y_catalogo.sql): fotos de perfil y portada, catálogo de trabajos del sastre.
   4. [`20261029090000_fichas_medidas.sql`](migrations/20261029090000_fichas_medidas.sql): fichas de medidas compartidas cliente–taller.
   5. [`20261030090000_pedidos_realtime.sql`](migrations/20261030090000_pedidos_realtime.sql): pedidos en tiempo real (el cliente ve al instante los cambios del taller).
   6. [`20261031090000_mi_negocio.sql`](migrations/20261031090000_mi_negocio.sql): "Mi Negocio": logo, horario, servicios del taller y edición por todo el equipo, en tiempo real.
   7. [`20261101090000_solicitudes_y_fotos_chat.sql`](migrations/20261101090000_solicitudes_y_fotos_chat.sql): rechazar solicitudes avisando al cliente por el chat, y fotos en el chat.
   8. [`20261102090000_medicion_camara.sql`](migrations/20261102090000_medicion_camara.sql): medidas con la cámara (sello en la ficha), historial de cada medida y pedir medidas por el chat.
   9. [`20261109121056_finanzas_ingresos_pedidos.sql`](migrations/20261109121056_finanzas_ingresos_pedidos.sql): ingresos de los pedidos para las finanzas del taller.
   10. [`20261109153844_ubicacion_taller_registro.sql`](migrations/20261109153844_ubicacion_taller_registro.sql): dirección y ubicación del taller desde el registro.
   11. [`20261109155256_nombre_taller_unico.sql`](migrations/20261109155256_nombre_taller_unico.sql): el nombre del taller no se repite.
   12. [`20261110090000_chat_eliminar_y_enviar_medidas.sql`](migrations/20261110090000_chat_eliminar_y_enviar_medidas.sql): eliminar mensajes del chat, enviar medidas del cliente al taller y validar los valores de las medidas.
   13. [`20261111090000_resenas.sql`](migrations/20261111090000_resenas.sql): reseñas mutuas cliente–taller de los pedidos entregados (`resenas`, vista `resumen_talleres`, RPC `calificar_pedido` y `resumen_clientes`).
   14. [`20261112090000_dias_anticipacion.sql`](migrations/20261112090000_dias_anticipacion.sql): días mínimos de anticipación de cada taller (`talleres.dias_anticipacion`); la fecha de entrega de un pedido no puede ser antes.
   15. [`20261113090000_cliente_se_une_a_taller.sql`](migrations/20261113090000_cliente_se_une_a_taller.sql): RPC `mi_registro_en_taller` para que el cliente escriba o pida a cualquier taller del mapa (crea o enlaza su registro en `clientes`).
   16. [`20261114090000_agenda_y_notificaciones.sql`](migrations/20261114090000_agenda_y_notificaciones.sql): agenda de citas (`citas`, RPC `solicitar_cita`) y notificaciones en tiempo real (`notificaciones`, creadas por triggers de pedidos, mensajes, reseñas y citas).
   17. [`20261115090000_recepcion.sql`](migrations/20261115090000_recepcion.sql): rol de recepción ("El Mostrador"): sastre asignado a pedidos y citas (`sastre_id`, con aviso al asignado y a recepción cuando la prenda está lista) y cierres de caja diarios (`cierres_caja`).
   Si la base ya tiene la 1 y faltan las demás, basta con ejecutar
   [`scripts/aplicar_migraciones_pendientes.sql`](scripts/aplicar_migraciones_pendientes.sql)
   (2, 3 y 4 juntas; se puede ejecutar más de una vez).
3. Copiar la **Publishable key** (Project Settings -> API Keys) en
   `lib/core/supabase_config.dart`.

Para cambios posteriores, crear un archivo nuevo en `migrations/` con fecha
(`AAAAMMDDhhmmss_descripcion.sql`); nunca editar uno ya aplicado.

## Modelo

| Tabla | Para qué |
|---|---|
| `profiles` | Una fila por cuenta (la crea el trigger `handle_new_user`). |
| `talleres` | Cada sastrería. Directorio visible para todos los usuarios con sesión. |
| `taller_members` | Personal del taller y su rol: `admin`, `receptionist`, `tailor`. Sin fila aquí = cliente. |
| `clientes` | Clientes de cada taller. `perfil_id` se enlaza si el cliente tiene cuenta con el mismo correo confirmado. |
| `catalogo_prendas` | Catálogo de trabajos: foto, nombre y `precio_base`. `creado_por` = quien lo subió (el sastre edita los suyos, el admin todos). |
| `fichas_medidas` | Fichas de medidas (dama o caballero) de la cuenta del cliente (`perfil_id`) o de su registro en un taller (`cliente_id`). El cliente y el personal de sus talleres las ven y editan; ninguna medida es obligatoria. `medidas_camara` marca las que se tomaron con la cámara (las fotos no se guardan). |
| `historial_medidas` | Cada valor que tuvo una medida de una ficha (lo registra un trigger). Lo ve quien ve la ficha. |
| `medidas_clientes` | Antigua ficha única por cliente; sus datos se copiaron a `fichas_medidas`. |
| `pedidos` | Estados: `Pendiente`, `En proceso`, `Terminado`, `Entregado`. |
| `pagos` | Abonos y pagos finales de un pedido. |
| `egresos` | Gastos del taller. |
| `materiales` | Inventario; alerta cuando `cantidad <= stock_minimo`. |
| `pedidos_con_saldo` (vista) | Pedidos con `total_pagado` y `saldo`. |
| `conversaciones` | Un chat por (taller, cliente), con último mensaje y no leídos de cada lado. |
| `mensajes` | Mensajes del chat. El servidor fija autor, lado (`de_taller`) y hora. `medidas_pedidas`: medidas que el taller le pide al cliente. |

Convención: `profiles`, `talleres`, `taller_members` usan columnas en inglés;
el resto de tablas, en español.

## Registro

- **Cliente:** `auth.signUp(data: {full_name, phone, city})`.
- **Dueño de taller:** `auth.signUp(data: {full_name, phone, taller_name, specialty, address, years_experience})`.
  El trigger crea perfil + taller + membresía `admin` en una sola transacción.
- **Personal:** el admin lo registra y lo agrega a `taller_members`.

## Recuperar contraseña

Sirve igual para clientes, sastres y administradores (pantalla
`lib/views/auth/recuperar_contrasena_view.dart`): la app pide el correo,
Supabase envía un **código** y un enlace, la persona escribe el código y
crea su contraseña nueva.

Para que el correo traiga el código hay que configurar una vez la plantilla:
**Authentication -> Emails -> Reset Password**, pegar
[`plantillas/recuperar_contrasena.html`](plantillas/recuperar_contrasena.html)
(usa `{{ .Token }}` para el código y `{{ .ConfirmationURL }}` para el enlace).
En **Authentication -> URL Configuration -> Redirect URLs** debe estar
`io.supabase.modistapp://login-callback` para que el enlace abra la app en
el celular.

## Permisos (RLS)

| | admin | receptionist | tailor | cliente con cuenta |
|---|---|---|---|---|
| Clientes, medidas, pedidos | todo | todo | ver / crear / editar | solo lo suyo (lectura) |
| Pagos | todo | ver / registrar | — | solo lo suyo (lectura) |
| Egresos | todo | todo | — | — |
| Materiales | todo | todo | ver | — |
| Catálogo | todo | ver | ver, agregar, editar/eliminar lo suyo | ver |
| Taller y personal | todo | ver | ver | ver talleres |

Sin sesión (`anon`) no se puede leer ninguna tabla.

## Verificar el esquema

[`scripts/exportar_esquema.sql`](scripts/exportar_esquema.sql) devuelve en un JSON
las tablas, restricciones, políticas, funciones y triggers reales.

## Finanzas
Aplicar también la migración `20261109121056_finanzas_ingresos_pedidos.sql`.
La tabla `ingresos` guarda un registro por pedido terminado o entregado,
con el precio total, el número del pedido, la prenda y las observaciones.
Los pedidos completados existentes se incorporan al instalarla.
Los abonos de `pagos` no se suman nuevamente a estos ingresos.
El ingreso se conserva si se reabre un pedido; volver a terminarlo no duplica
el registro. Corregir precio o motivo de un pedido completado actualiza su ingreso.
Un pedido con ingreso no puede borrarse, para conservar el registro financiero.
Administración y recepción pueden consultar ingresos y registrar gastos.

## Ubicación de los talleres
La migración `20261109153844_ubicacion_taller_registro.sql` hace que el registro
copie `latitude` y `longitude` desde los datos enviados por el formulario a
`talleres`. Recupera también coordenadas numéricas válidas de registros existentes
que no tenían ubicación, sin sobrescribir las ubicaciones ya guardadas.

## Nombre del taller
La migración `20261109155256_nombre_taller_unico.sql` impide nombres repetidos
ignorando mayúsculas y espacios repetidos. El formulario consulta
`nombre_taller_disponible` antes del registro; el índice único protege también
contra registros simultáneos y cambios de nombre. La consulta pública devuelve
solo disponibilidad del nombre comercial, sin datos de usuarios ni correos.
