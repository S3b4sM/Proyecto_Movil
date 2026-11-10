-- =====================================================================
-- Chat: eliminar mensajes y enviar medidas; validación de medidas
-- =====================================================================
-- Ejecutar una vez, después de 20261109155256_nombre_taller_unico.sql:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
--
-- * mensajes.eliminado: quien escribió un mensaje puede eliminarlo para
--   todos (RPC eliminar_mensaje). Queda "Se eliminó este mensaje" y se
--   borran el texto, la foto y las medidas.
-- * mensajes.medidas_enviadas: el cliente le envía al taller una copia
--   de una de sus fichas de medidas.
-- * Las medidas de las fichas deben ser números en un rango razonable.
-- Solo agrega cosas; no borra datos. Se puede ejecutar más de una vez.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Columnas nuevas de mensajes
-- ---------------------------------------------------------------------
alter table public.mensajes
  add column if not exists eliminado boolean not null default false,
  add column if not exists medidas_enviadas jsonb;

do $$
begin
  if not exists (select 1 from pg_constraint
                 where conname = 'mensajes_medidas_enviadas_forma') then
    alter table public.mensajes
      add constraint mensajes_medidas_enviadas_forma
      check (medidas_enviadas is null or (
        jsonb_typeof(medidas_enviadas) = 'object'
        and jsonb_typeof(medidas_enviadas -> 'datos') = 'object'
        and medidas_enviadas ->> 'genero' in ('dama', 'caballero')
      ));
  end if;
end $$;

-- Un mensaje nuevo nunca llega ya eliminado.
create or replace function public.mensajes_nuevo_no_eliminado()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.eliminado := false;
  return new;
end;
$$;

drop trigger if exists mensajes_nuevo_no_eliminado on public.mensajes;
create trigger mensajes_nuevo_no_eliminado
  before insert on public.mensajes
  for each row execute function public.mensajes_nuevo_no_eliminado();


-- ---------------------------------------------------------------------
-- RPC: eliminar un mensaje propio para todos
-- ---------------------------------------------------------------------
-- Devuelve la URL de la foto que tenía (o null) para que la app borre el
-- archivo del bucket.
create or replace function public.eliminar_mensaje(p_mensaje_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_mensaje public.mensajes;
begin
  select * into v_mensaje from public.mensajes where id = p_mensaje_id;

  if v_mensaje.id is null or v_mensaje.autor_id is distinct from auth.uid() then
    raise exception 'Solo puedes eliminar tus propios mensajes' using errcode = '42501';
  end if;
  if v_mensaje.eliminado then
    return null;
  end if;

  update public.mensajes
  set eliminado        = true,
      contenido        = 'Se eliminó este mensaje',
      imagen_url       = null,
      medidas_pedidas  = null,
      medidas_enviadas = null
  where id = p_mensaje_id;

  -- Si era el último, el resumen de la conversación tampoco lo muestra
  update public.conversaciones cv
  set ultimo_mensaje = 'Se eliminó este mensaje'
  where cv.id = v_mensaje.conversacion_id
    and not exists (
      select 1 from public.mensajes m
      where m.conversacion_id = cv.id and m.created_at > v_mensaje.created_at
    );

  return v_mensaje.imagen_url;
end;
$$;

revoke execute on function public.eliminar_mensaje(uuid) from anon, public;
grant execute on function public.eliminar_mensaje(uuid) to authenticated, service_role;

-- Quien subió una foto del chat la puede borrar del bucket.
drop policy if exists "chat_fotos: quien la subió la borra" on storage.objects;
create policy "chat_fotos: quien la subió la borra"
  on storage.objects for delete to authenticated
  using (bucket_id = 'chat_fotos' and owner_id = (select auth.uid())::text);


-- ---------------------------------------------------------------------
-- Validación de los valores de las fichas de medidas
-- ---------------------------------------------------------------------
-- Cada medida es un número: la estatura entre 0.5 y 2.5 m y las demás
-- entre 1 y 260 cm (la app aplica además rangos por medida).
create or replace function public.fichas_medidas_validar()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_clave text;
  v_valor text;
  v_numero numeric;
begin
  for v_clave, v_valor in select key, value from jsonb_each_text(new.datos) loop
    if v_valor !~ '^[0-9]+(\.[0-9]+)?$' then
      raise exception 'La medida "%" no es un número válido', v_clave using errcode = '22023';
    end if;
    v_numero := v_valor::numeric;
    if v_clave = 'estatura' then
      if v_numero < 0.5 or v_numero > 2.5 then
        raise exception 'La estatura debe estar entre 0.5 y 2.5 m' using errcode = '22023';
      end if;
    elsif v_numero < 1 or v_numero > 260 then
      raise exception 'La medida "%" debe estar entre 1 y 260 cm', v_clave using errcode = '22023';
    end if;
  end loop;
  return new;
end;
$$;

drop trigger if exists fichas_medidas_validar on public.fichas_medidas;
create trigger fichas_medidas_validar
  before insert or update of datos on public.fichas_medidas
  for each row execute function public.fichas_medidas_validar();

commit;
