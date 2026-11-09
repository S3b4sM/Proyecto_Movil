-- Ingresos devengados al terminar un pedido. Los pagos son cobros separados.
begin;
create table public.ingresos (
  id uuid primary key default gen_random_uuid(),
  taller_id uuid not null references public.talleres(id) on delete cascade,
  pedido_id uuid not null unique,
  monto numeric(12,2) not null check (monto >= 0),
  concepto text not null check (length(trim(concepto)) > 0),
  created_at timestamptz not null default now(),
  foreign key (pedido_id, taller_id) references public.pedidos(id,taller_id) on delete restrict
);
create index ingresos_taller_fecha_idx on public.ingresos(taller_id,created_at desc);
alter table public.ingresos enable row level security;
revoke all on public.ingresos from anon, authenticated;
grant select on public.ingresos to authenticated;
grant all on public.ingresos to service_role;
create policy "ingresos: finanzas consulta" on public.ingresos for select to authenticated
using (public.es_miembro(taller_id, array['admin','receptionist']::public.app_role[]));

-- Función privada: solo el trigger puede escribir los ingresos. Necesita
-- privilegios para registrar cuando un sastre (sin acceso financiero) termina.
create schema if not exists finanzas_privado;
revoke all on schema finanzas_privado from public, anon, authenticated;
create function finanzas_privado.registrar_ingreso_pedido()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is not null and not public.es_miembro(new.taller_id) then
    raise exception 'No pertenece al taller' using errcode = '42501';
  end if;
  if new.estado in ('Terminado','Entregado') then
    insert into public.ingresos(taller_id,pedido_id,monto,concepto)
    values (new.taller_id,new.id,new.precio_total,
      'Pedido #' || left(new.id::text,8) || ' · ' ||
      coalesce((select nombre from public.catalogo_prendas where id=new.prenda_id),'Confección') ||
      coalesce(' · ' || nullif(btrim(new.observaciones),''),''))
    on conflict(pedido_id) do update
      set monto=excluded.monto, concepto=excluded.concepto;
  end if;
  return new;
end;
$$;
revoke all on function finanzas_privado.registrar_ingreso_pedido() from public, anon, authenticated;
create trigger pedidos_registrar_ingreso
after insert or update of estado,precio_total,observaciones,prenda_id on public.pedidos
for each row execute function finanzas_privado.registrar_ingreso_pedido();

-- Recupera los pedidos completados antes de instalar el módulo.
insert into public.ingresos(taller_id,pedido_id,monto,concepto,created_at)
select p.taller_id,p.id,p.precio_total,
  'Pedido #' || left(p.id::text,8) || ' · ' || coalesce(c.nombre,'Confección') ||
  coalesce(' · ' || nullif(btrim(p.observaciones),''),''),
  p.updated_at
from public.pedidos p left join public.catalogo_prendas c on c.id=p.prenda_id
where p.estado in ('Terminado','Entregado')
on conflict(pedido_id) do nothing;

do $$
begin
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='ingresos') then
    alter publication supabase_realtime add table public.ingresos;
  end if;
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='egresos') then
    alter publication supabase_realtime add table public.egresos;
  end if;
end;
$$;
commit;

