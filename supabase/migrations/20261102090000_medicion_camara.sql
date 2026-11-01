-- =====================================================================
-- Medidas con la cámara, historial de medidas y pedir medidas por chat
-- =====================================================================
-- Ejecutar una vez, después de 20261101090000_solicitudes_y_fotos_chat.sql:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
--
-- * fichas_medidas.medidas_camara: qué medidas se tomaron con la cámara
--   ({"cintura": {"confianza": "media", "fecha": "2026-11-02"}}). El
--   sastre ve el sello "Medido con cámara". Las fotos NO se guardan.
-- * historial_medidas: cada valor que tuvo una medida (lo registra un
--   trigger), para mostrar "Tu cintura cambió 2 cm desde marzo".
-- * mensajes.medidas_pedidas: el taller le pide medidas al cliente desde
--   el chat y el cliente las toma con un toque.
-- Solo agrega cosas; no borra datos. Se puede ejecutar más de una vez.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Medidas tomadas con la cámara
-- ---------------------------------------------------------------------
alter table public.fichas_medidas
  add column if not exists medidas_camara jsonb not null default '{}'::jsonb;

do $$
begin
  if not exists (select 1 from pg_constraint
                 where conname = 'fichas_medidas_medidas_camara_objeto') then
    alter table public.fichas_medidas
      add constraint fichas_medidas_medidas_camara_objeto
      check (jsonb_typeof(medidas_camara) = 'object');
  end if;
end $$;


-- ---------------------------------------------------------------------
-- Historial de medidas
-- ---------------------------------------------------------------------
create table if not exists public.historial_medidas (
  id          bigint generated always as identity primary key,
  ficha_id    uuid not null references public.fichas_medidas (id) on delete cascade,
  clave       text not null,
  valor       text,               -- null: la medida se borró
  de_camara   boolean not null default false,
  autor_id    uuid references public.profiles (id) on delete set null,
  created_at  timestamptz not null default now()
);

create index if not exists historial_medidas_ficha_idx
  on public.historial_medidas (ficha_id, created_at);

-- Registra las medidas que cambiaron al crear o editar una ficha
create or replace function public.fichas_medidas_historial()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_clave text;
  v_nuevo text;
  v_viejo text;
begin
  for v_clave in
    select jsonb_object_keys(new.datos)
    union
    select jsonb_object_keys(case when tg_op = 'UPDATE' then old.datos else '{}'::jsonb end)
  loop
    v_nuevo := nullif(trim(new.datos ->> v_clave), '');
    v_viejo := case when tg_op = 'UPDATE'
                    then nullif(trim(old.datos ->> v_clave), '') end;
    if v_nuevo is distinct from v_viejo then
      insert into public.historial_medidas (ficha_id, clave, valor, de_camara, autor_id)
      values (new.id, v_clave, v_nuevo,
              coalesce(new.medidas_camara ? v_clave, false),
              auth.uid());
    end if;
  end loop;
  return null;
end;
$$;

drop trigger if exists fichas_medidas_historial on public.fichas_medidas;
create trigger fichas_medidas_historial
  after insert or update of datos on public.fichas_medidas
  for each row execute function public.fichas_medidas_historial();

revoke execute on function public.fichas_medidas_historial() from anon, public;

-- Punto de partida: los valores actuales de las fichas que ya existían
insert into public.historial_medidas (ficha_id, clave, valor, autor_id, created_at)
select f.id, d.key, trim(d.value), f.actualizado_por, f.updated_at
from public.fichas_medidas f
cross join lateral jsonb_each_text(f.datos) d
where nullif(trim(d.value), '') is not null
  and not exists (select 1 from public.historial_medidas h where h.ficha_id = f.id);

-- Lo ve quien puede ver la ficha. Solo escribe el trigger.
alter table public.historial_medidas enable row level security;

drop policy if exists "historial medidas: ver" on public.historial_medidas;
create policy "historial medidas: ver"
  on public.historial_medidas for select to authenticated
  using (exists (select 1 from public.fichas_medidas f where f.id = ficha_id));

revoke all on public.historial_medidas from anon;
grant select on public.historial_medidas to authenticated;


-- ---------------------------------------------------------------------
-- Pedir medidas por el chat
-- ---------------------------------------------------------------------
alter table public.mensajes
  add column if not exists medidas_pedidas text[];

do $$
begin
  if not exists (select 1 from pg_constraint
                 where conname = 'mensajes_medidas_pedidas_limite') then
    alter table public.mensajes
      add constraint mensajes_medidas_pedidas_limite
      check (medidas_pedidas is null or cardinality(medidas_pedidas) between 1 and 40);
  end if;
end $$;

commit;
