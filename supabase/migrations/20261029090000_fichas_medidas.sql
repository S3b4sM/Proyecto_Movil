-- =====================================================================
-- Fichas de medidas compartidas entre el cliente y sus talleres
-- =====================================================================
-- Ejecutar una vez, después de 20261028090000_perfil_y_catalogo.sql:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
--
-- Una ficha (dama o caballero) pertenece a:
--   * la CUENTA del cliente (perfil_id): la crea él en "Mis medidas" y
--     la ven y pueden editar los talleres donde está registrado; o
--   * el REGISTRO del cliente en un taller (cliente_id), cuando no usa la
--     app: la crea el personal del taller. Si luego se registra con ese
--     correo, también la ve.
-- Ninguna medida es obligatoria: datos guarda solo las que se llenaron.
-- =====================================================================

begin;

create table if not exists public.fichas_medidas (
  id               uuid primary key default gen_random_uuid(),
  perfil_id        uuid references public.profiles (id) on delete cascade,
  cliente_id       uuid references public.clientes (id) on delete cascade,
  nombre           text not null default 'Mis medidas'
                   check (length(trim(nombre)) between 1 and 60),
  genero           text not null default 'caballero'
                   check (genero in ('dama', 'caballero')),
  datos            jsonb not null default '{}'::jsonb
                   check (jsonb_typeof(datos) = 'object'),
  notas            text,
  actualizado_por  uuid references public.profiles (id) on delete set null,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  -- Exactamente un dueño: la cuenta o el registro en el taller
  check (num_nonnulls(perfil_id, cliente_id) = 1)
);

create index if not exists fichas_medidas_perfil_idx on public.fichas_medidas (perfil_id);
create index if not exists fichas_medidas_cliente_idx on public.fichas_medidas (cliente_id);


-- ---------------------------------------------------------------------
-- Quién editó por última vez (lo fija el servidor)
-- ---------------------------------------------------------------------
create or replace function public.fichas_medidas_auditar()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.actualizado_por := coalesce(auth.uid(), new.actualizado_por);
  new.updated_at := now();
  if tg_op = 'UPDATE' then
    -- El dueño de la ficha no cambia al editarla
    new.perfil_id := old.perfil_id;
    new.cliente_id := old.cliente_id;
    new.created_at := old.created_at;
  end if;
  return new;
end;
$$;

drop trigger if exists fichas_medidas_auditar on public.fichas_medidas;
create trigger fichas_medidas_auditar
  before insert or update on public.fichas_medidas
  for each row execute function public.fichas_medidas_auditar();


-- ---------------------------------------------------------------------
-- Autorización
-- ---------------------------------------------------------------------
-- Ver y editar: el dueño de la cuenta, el cliente enlazado al registro,
-- o el personal de un taller donde ese cliente está registrado.
create or replace function public.puedo_gestionar_ficha(
  p_perfil_id uuid,
  p_cliente_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select
    (p_perfil_id is not null and p_perfil_id = auth.uid())
    or (p_cliente_id is not null and (
          public.es_mi_cliente(p_cliente_id)
          or exists (
            select 1 from public.clientes c
            where c.id = p_cliente_id and public.es_miembro(c.taller_id)
          )))
    or (p_perfil_id is not null and exists (
          select 1 from public.clientes c
          where c.perfil_id = p_perfil_id and public.es_miembro(c.taller_id)
        ));
$$;

-- Eliminar: el dueño de la cuenta borra sus fichas; las de un registro
-- las borra el personal de ese taller. El taller no borra fichas que
-- son de la cuenta del cliente.
create or replace function public.puedo_eliminar_ficha(
  p_perfil_id uuid,
  p_cliente_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select
    (p_perfil_id is not null and p_perfil_id = auth.uid())
    or (p_cliente_id is not null and exists (
          select 1 from public.clientes c
          where c.id = p_cliente_id and public.es_miembro(c.taller_id)
        ));
$$;

revoke execute on function public.puedo_gestionar_ficha(uuid, uuid) from anon, public;
revoke execute on function public.puedo_eliminar_ficha(uuid, uuid) from anon, public;
revoke execute on function public.fichas_medidas_auditar() from anon, public;
grant execute on function public.puedo_gestionar_ficha(uuid, uuid) to authenticated, service_role;
grant execute on function public.puedo_eliminar_ficha(uuid, uuid) to authenticated, service_role;

alter table public.fichas_medidas enable row level security;

drop policy if exists "fichas: ver" on public.fichas_medidas;
drop policy if exists "fichas: crear" on public.fichas_medidas;
drop policy if exists "fichas: editar" on public.fichas_medidas;
drop policy if exists "fichas: eliminar" on public.fichas_medidas;

create policy "fichas: ver"
  on public.fichas_medidas for select to authenticated
  using (public.puedo_gestionar_ficha(perfil_id, cliente_id));

create policy "fichas: crear"
  on public.fichas_medidas for insert to authenticated
  with check (public.puedo_gestionar_ficha(perfil_id, cliente_id));

create policy "fichas: editar"
  on public.fichas_medidas for update to authenticated
  using (public.puedo_gestionar_ficha(perfil_id, cliente_id))
  with check (public.puedo_gestionar_ficha(perfil_id, cliente_id));

create policy "fichas: eliminar"
  on public.fichas_medidas for delete to authenticated
  using (public.puedo_eliminar_ficha(perfil_id, cliente_id));

revoke all on public.fichas_medidas from anon;


-- ---------------------------------------------------------------------
-- Copiar las medidas que ya hubiera en medidas_clientes (una ficha del
-- taller por cliente). Solo la primera vez.
-- ---------------------------------------------------------------------
insert into public.fichas_medidas (cliente_id, nombre, genero, datos, created_at, updated_at)
select
  m.cliente_id,
  'Medidas del taller',
  case when m.datos_medidas ? 'busto' then 'dama' else 'caballero' end,
  m.datos_medidas - 'nombre_ficha' - 'genero' - 'notas',
  m.created_at,
  m.updated_at
from public.medidas_clientes m
-- Se omiten fichas de clientes que ya no existen
where exists (select 1 from public.clientes c where c.id = m.cliente_id)
and not exists (
  select 1 from public.fichas_medidas f
  where f.cliente_id = m.cliente_id and f.nombre = 'Medidas del taller'
);

commit;
