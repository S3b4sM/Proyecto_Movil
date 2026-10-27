# Base de datos (Supabase)

Proyecto: `xjnmqopvditzsyrihcyn`

## Montar la base de datos desde cero

1. Supabase Dashboard -> **SQL Editor** -> nueva consulta.
2. Pegar todo [`migrations/20261026120000_esquema_inicial.sql`](migrations/20261026120000_esquema_inicial.sql) y pulsar **Run**.
   Se ejecuta una sola vez, sobre una base vacía.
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
| `catalogo_prendas` | Prendas/servicios y su `precio_base`. |
| `medidas_clientes` | Ficha de medidas (JSONB), una por cliente. |
| `pedidos` | Estados: `Pendiente`, `En proceso`, `Terminado`, `Entregado`. |
| `pagos` | Abonos y pagos finales de un pedido. |
| `egresos` | Gastos del taller. |
| `materiales` | Inventario; alerta cuando `cantidad <= stock_minimo`. |
| `pedidos_con_saldo` (vista) | Pedidos con `total_pagado` y `saldo`. |

Convención: `profiles`, `talleres`, `taller_members` usan columnas en inglés;
el resto de tablas, en español.

## Registro

- **Cliente:** `auth.signUp(data: {full_name, phone, city})`.
- **Dueño de taller:** `auth.signUp(data: {full_name, phone, taller_name, specialty, address, years_experience})`.
  El trigger crea perfil + taller + membresía `admin` en una sola transacción.
- **Personal:** el admin lo registra y lo agrega a `taller_members`.

## Permisos (RLS)

| | admin | receptionist | tailor | cliente con cuenta |
|---|---|---|---|---|
| Clientes, medidas, pedidos | todo | todo | ver / crear / editar | solo lo suyo (lectura) |
| Pagos | todo | ver / registrar | — | solo lo suyo (lectura) |
| Egresos | todo | todo | — | — |
| Materiales | todo | todo | ver | — |
| Catálogo | todo | ver | ver | ver |
| Taller y personal | todo | ver | ver | ver talleres |

Sin sesión (`anon`) no se puede leer ninguna tabla.

## Verificar el esquema

[`scripts/exportar_esquema.sql`](scripts/exportar_esquema.sql) devuelve en un JSON
las tablas, restricciones, políticas, funciones y triggers reales.
