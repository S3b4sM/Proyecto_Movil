-- =====================================================================
-- Reseñas: el cliente califica al taller y el taller al cliente
-- =====================================================================
-- Ejecutar una vez, después de 20261110090000_chat_eliminar_y_enviar_medidas.sql:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
--
-- * Se califica un pedido ENTREGADO (de 1 a 5 estrellas, etiquetas rápidas
--   y comentario opcional). Una reseña por lado y por pedido; se puede
--   editar.
-- * Cliente -> taller: pública para todos (reputación del taller).
-- * Taller -> cliente: la ve el taller. El cliente la ve cuando él también
--   calificó ese pedido, o 14 días después (evita calificar "por venganza").
-- * resumen_clientes(): cada taller ve el promedio que le han dado TODOS
--   los talleres a un cliente (sin los comentarios de los otros talleres).
-- Solo agrega cosas; no borra datos. Se puede ejecutar más de una vez.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Tabla
-- ---------------------------------------------------------------------
create table if not exists public.resenas (
  id            uuid primary key default gen_random_uuid(),
  pedido_id     uuid not null references public.pedidos (id) on delete cascade,
  taller_id     uuid not null references public.talleres (id) on delete cascade,
  cliente_id    uuid not null references public.clientes (id) on delete cascade,
  -- Quién escribe: 'cliente' (califica al taller) o 'taller' (al cliente)
  autor         text not null check (autor in ('cliente', 'taller')),
  autor_id      uuid references public.profiles (id) on delete set null,
  -- Nombre que se muestra: "Ana G." o el nombre del taller
  autor_nombre  text not null default '',
  calificacion  smallint not null check (calificacion between 1 and 5),
  comentario    text check (comentario is null or length(comentario) <= 500),
  etiquetas     text[] not null default '{}' check (cardinality(etiquetas) <= 8),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  unique (pedido_id, autor)
);

create index if not exists resenas_taller_idx on public.resenas (taller_id, autor, created_at desc);
create index if not exists resenas_cliente_idx on public.resenas (cliente_id, autor);


-- ---------------------------------------------------------------------
-- RPC: calificar un pedido (el lado lo decide el servidor)
-- ---------------------------------------------------------------------
create or replace function public.calificar_pedido(
  p_pedido_id uuid,
  p_calificacion int,
  p_comentario text default null,
  p_etiquetas text[] default '{}'
)
returns public.resenas
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_pedido public.pedidos;
  v_autor text;
  v_nombre text;
  v_resena public.resenas;
begin
  select * into v_pedido from public.pedidos where id = p_pedido_id;
  if v_pedido.id is null then
    raise exception 'No se encontró el pedido' using errcode = 'P0002';
  end if;

  if public.es_miembro(v_pedido.taller_id) then
    v_autor := 'taller';
    select t.name into v_nombre from public.talleres t where t.id = v_pedido.taller_id;
  elsif public.es_mi_cliente(v_pedido.cliente_id) then
    v_autor := 'cliente';
    -- "Ana Gómez" -> "Ana G."
    select trim(split_part(trim(p.full_name), ' ', 1) || ' ' ||
                coalesce(nullif(left(split_part(trim(p.full_name), ' ', 2), 1), '') || '.', ''))
      into v_nombre
    from public.profiles p where p.id = auth.uid();
  else
    raise exception 'No puedes calificar este pedido' using errcode = '42501';
  end if;

  if v_pedido.estado <> 'Entregado' then
    raise exception 'Solo se pueden calificar pedidos entregados' using errcode = '22023';
  end if;
  if p_calificacion is null or p_calificacion not between 1 and 5 then
    raise exception 'La calificación debe ser de 1 a 5 estrellas' using errcode = '22023';
  end if;

  insert into public.resenas
    (pedido_id, taller_id, cliente_id, autor, autor_id, autor_nombre,
     calificacion, comentario, etiquetas)
  values
    (v_pedido.id, v_pedido.taller_id, v_pedido.cliente_id, v_autor, auth.uid(),
     coalesce(nullif(v_nombre, ''), case v_autor when 'taller' then 'Taller' else 'Cliente' end),
     p_calificacion, nullif(trim(coalesce(p_comentario, '')), ''), coalesce(p_etiquetas, '{}'))
  on conflict (pedido_id, autor) do update
    set calificacion = excluded.calificacion,
        comentario   = excluded.comentario,
        etiquetas    = excluded.etiquetas,
        autor_id     = excluded.autor_id,
        updated_at   = now()
  returning * into v_resena;

  return v_resena;
end;
$$;

revoke execute on function public.calificar_pedido(uuid, int, text, text[]) from anon, public;
grant execute on function public.calificar_pedido(uuid, int, text, text[]) to authenticated, service_role;


-- ---------------------------------------------------------------------
-- Permisos (solo lectura directa; se escribe con calificar_pedido)
-- ---------------------------------------------------------------------
-- ¿El cliente ya calificó ese pedido? (función aparte: una política que
-- consulta su propia tabla entra en recursión)
create or replace function public.cliente_califico_pedido(p_pedido_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.resenas r
    where r.pedido_id = p_pedido_id and r.autor = 'cliente'
  );
$$;

revoke execute on function public.cliente_califico_pedido(uuid) from anon, public;
grant execute on function public.cliente_califico_pedido(uuid) to authenticated, service_role;

alter table public.resenas enable row level security;
revoke all on public.resenas from anon;
revoke insert, update, delete on public.resenas from authenticated;

drop policy if exists "resenas: las de los talleres son públicas" on public.resenas;
create policy "resenas: las de los talleres son públicas"
  on public.resenas for select to authenticated
  using (autor = 'cliente');

drop policy if exists "resenas: las de los clientes, el taller y el cliente" on public.resenas;
create policy "resenas: las de los clientes, el taller y el cliente"
  on public.resenas for select to authenticated
  using (
    autor = 'taller' and (
      public.es_miembro(taller_id)
      or (public.es_mi_cliente(cliente_id) and (
            created_at < now() - interval '14 days'
            or public.cliente_califico_pedido(pedido_id)))
    )
  );


-- ---------------------------------------------------------------------
-- Resumen de cada taller (promedio y cuántas de cada estrella)
-- ---------------------------------------------------------------------
create or replace view public.resumen_talleres
with (security_invoker = true) as
select
  taller_id,
  round(avg(calificacion)::numeric, 1) as promedio,
  count(*)::int as total,
  count(*) filter (where calificacion = 5)::int as cinco,
  count(*) filter (where calificacion = 4)::int as cuatro,
  count(*) filter (where calificacion = 3)::int as tres,
  count(*) filter (where calificacion = 2)::int as dos,
  count(*) filter (where calificacion = 1)::int as una
from public.resenas
where autor = 'cliente'
group by taller_id;

revoke all on public.resumen_talleres from anon;
grant select on public.resumen_talleres to authenticated;


-- ---------------------------------------------------------------------
-- RPC: reputación de clientes en todos los talleres
-- ---------------------------------------------------------------------
-- Para cada cliente pedido (de un taller del que es miembro quien llama),
-- el promedio de lo que le calificaron todos los talleres donde tiene
-- registro con la misma cuenta. Solo números, sin comentarios.
create or replace function public.resumen_clientes(p_cliente_ids uuid[])
returns table (cliente_id uuid, promedio numeric, total int)
language sql
stable
security definer
set search_path = ''
as $$
  select c.id,
         round(avg(r.calificacion)::numeric, 1),
         count(r.id)::int
  from public.clientes c
  join public.clientes otro
    on otro.id = c.id or (c.perfil_id is not null and otro.perfil_id = c.perfil_id)
  join public.resenas r
    on r.cliente_id = otro.id and r.autor = 'taller'
  where c.id = any (p_cliente_ids)
    and (public.es_miembro(c.taller_id) or public.es_mi_cliente(c.id))
  group by c.id;
$$;

revoke execute on function public.resumen_clientes(uuid[]) from anon, public;
grant execute on function public.resumen_clientes(uuid[]) to authenticated, service_role;

commit;
