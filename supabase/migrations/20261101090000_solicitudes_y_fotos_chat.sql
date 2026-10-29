-- =====================================================================
-- Rechazar solicitudes y enviar fotos por el chat
-- =====================================================================
-- Ejecutar una vez, después de 20261031090000_mi_negocio.sql:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
--
-- * rechazar_solicitud(pedido): el taller rechaza una solicitud
--   pendiente. Se avisa al cliente con un mensaje en su chat con el taller
--   y la solicitud se borra (como si no hubiera llegado).
-- * mensajes.imagen_url: fotos en el chat, guardadas en el bucket público
--   "chat_fotos" dentro de la carpeta de la conversación.
-- Solo agrega cosas; no borra datos. Se puede ejecutar más de una vez.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Rechazar una solicitud
-- ---------------------------------------------------------------------
create or replace function public.rechazar_solicitud(p_pedido_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_pedido public.pedidos%rowtype;
  v_conversacion uuid;
  v_detalle text;
begin
  select * into v_pedido from public.pedidos where id = p_pedido_id;
  if not found then
    raise exception 'La solicitud ya no existe' using errcode = 'P0002';
  end if;

  if not public.es_miembro(v_pedido.taller_id) then
    raise exception 'No tienes permiso para rechazar esta solicitud'
      using errcode = '42501';
  end if;

  if v_pedido.estado <> 'Pendiente' then
    raise exception 'Solo se pueden rechazar solicitudes pendientes'
      using errcode = '22023';
  end if;

  -- Conversación del taller con el cliente (se crea si no existe)
  insert into public.conversaciones (taller_id, cliente_id)
  values (v_pedido.taller_id, v_pedido.cliente_id)
  on conflict (taller_id, cliente_id) do nothing;

  select id into v_conversacion
  from public.conversaciones
  where taller_id = v_pedido.taller_id and cliente_id = v_pedido.cliente_id;

  v_detalle := nullif(trim(coalesce(v_pedido.observaciones, '')), '');

  -- El trigger de mensajes marca el mensaje como del taller
  insert into public.mensajes (conversacion_id, taller_id, contenido)
  values (
    v_conversacion,
    v_pedido.taller_id,
    'Lo sentimos, no pudimos aceptar tu solicitud'
      || case when v_detalle is null then ''
              else ' "' || left(v_detalle, 120) || '"' end
      || '. Si quieres, escríbenos por aquí o busca otro taller en el mapa.'
  );

  delete from public.pedidos where id = p_pedido_id;
end;
$$;

revoke execute on function public.rechazar_solicitud(uuid) from anon, public;
grant execute on function public.rechazar_solicitud(uuid) to authenticated, service_role;


-- ---------------------------------------------------------------------
-- Fotos en el chat
-- ---------------------------------------------------------------------
alter table public.mensajes
  add column if not exists imagen_url text;

-- ¿El usuario actual participa en la conversación (taller o cliente)?
create or replace function public.puedo_usar_conversacion(p_conversacion_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.conversaciones cv
    where cv.id = p_conversacion_id
      and (public.es_miembro(cv.taller_id) or public.es_mi_conversacion(cv.id))
  );
$$;

revoke execute on function public.puedo_usar_conversacion(uuid) from anon, public;
grant execute on function public.puedo_usar_conversacion(uuid) to authenticated, service_role;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('chat_fotos', 'chat_fotos', true, 10485760,
        array['image/jpeg', 'image/png', 'image/webp', 'image/gif', 'image/heic'])
on conflict (id) do nothing;

drop policy if exists "chat_fotos: los participantes suben" on storage.objects;
create policy "chat_fotos: los participantes suben"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'chat_fotos'
    and public.puedo_usar_conversacion(((storage.foldername(name))[1])::uuid)
  );

commit;
