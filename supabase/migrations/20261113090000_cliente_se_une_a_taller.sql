-- =====================================================================
-- El cliente se registra en un taller desde el mapa (para chatear o pedir)
-- =====================================================================
-- Ejecutar una vez, después de 20261112090000_dias_anticipacion.sql:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
--
-- RPC mi_registro_en_taller(taller): devuelve el registro (clientes.id) del
-- usuario actual en ese taller. Si no existe lo crea con los datos de su
-- perfil; si el taller ya lo tenía registrado con su correo confirmado, lo
-- enlaza a su cuenta. Así el cliente puede abrir el chat o solicitar un
-- pedido a cualquier taller del mapa sin que el personal lo cree antes.
-- Solo agrega cosas; no borra datos. Se puede ejecutar más de una vez.
-- =====================================================================

begin;

create or replace function public.mi_registro_en_taller(p_taller_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
  v_nombre text;
  v_telefono text;
  v_correo text;
begin
  if auth.uid() is null then
    raise exception 'Inicia sesión para continuar' using errcode = '42501';
  end if;
  if not exists (select 1 from public.talleres where id = p_taller_id) then
    raise exception 'No se encontró el taller' using errcode = 'P0002';
  end if;
  if public.es_miembro(p_taller_id) then
    raise exception 'Haces parte de este taller' using errcode = '22023';
  end if;

  -- Ya tiene registro con su cuenta
  select c.id into v_id
  from public.clientes c
  where c.taller_id = p_taller_id and c.perfil_id = auth.uid()
  order by c.created_at
  limit 1;
  if v_id is not null then
    return v_id;
  end if;

  select coalesce(nullif(trim(p.full_name), ''), 'Cliente'), nullif(trim(p.phone), '')
    into v_nombre, v_telefono
  from public.profiles p where p.id = auth.uid();

  -- Solo correos confirmados (no se puede reclamar el registro de otro)
  select u.email into v_correo
  from auth.users u
  where u.id = auth.uid() and u.email_confirmed_at is not null;

  -- El taller ya lo había registrado con ese correo: se enlaza
  if v_correo is not null then
    update public.clientes c
    set perfil_id = auth.uid()
    where c.id = (
      select c2.id from public.clientes c2
      where c2.taller_id = p_taller_id and c2.perfil_id is null
        and lower(c2.email) = lower(v_correo)
      limit 1
    )
    returning c.id into v_id;
    if v_id is not null then
      return v_id;
    end if;
  end if;

  -- El correo es único por taller: si otro registro ya lo usa, va sin correo
  if exists (select 1 from public.clientes c
             where c.taller_id = p_taller_id and lower(c.email) = lower(v_correo)) then
    v_correo := null;
  end if;

  insert into public.clientes (taller_id, perfil_id, nombre_completo, email, telefono)
  values (p_taller_id, auth.uid(), coalesce(v_nombre, 'Cliente'), v_correo, v_telefono)
  returning id into v_id;
  return v_id;
end;
$$;

revoke execute on function public.mi_registro_en_taller(uuid) from anon, public;
grant execute on function public.mi_registro_en_taller(uuid) to authenticated, service_role;

commit;
