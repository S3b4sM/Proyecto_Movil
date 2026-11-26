-- =====================================================================
-- Chat: eliminar una conversación solo para mí
-- =====================================================================
-- Ejecutar una vez, después de 20261115090000_recepcion.sql:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
-- Se puede ejecutar más de una vez sin errores. Solo agrega cosas; no
-- borra datos.
--
-- El cliente y cualquier miembro del taller (admin, sastre o recepción)
-- pueden quitar un chat de su lista, como en WhatsApp:
-- * El chat desaparece solo del lado de quien lo elimina; la otra parte
--   conserva todo el historial.
-- * Los mensajes anteriores dejan de mostrarse para ese lado.
-- * Si llega un mensaje nuevo, el chat vuelve a aparecer solo con lo
--   nuevo.
-- Del lado del taller la marca es del taller: si un miembro elimina el
-- chat, deja de verse para todo el personal.
-- =====================================================================

begin;

alter table public.conversaciones
  add column if not exists borrado_taller_at  timestamptz,
  add column if not exists borrado_cliente_at timestamptz;

comment on column public.conversaciones.borrado_taller_at is
  'El taller eliminó el chat de su lista en este momento; solo ve mensajes posteriores.';
comment on column public.conversaciones.borrado_cliente_at is
  'El cliente eliminó el chat de su lista en este momento; solo ve mensajes posteriores.';

-- ---------------------------------------------------------------------
-- RPC: eliminar la conversación del lado de quien llama
-- ---------------------------------------------------------------------
-- No hay política de UPDATE en conversaciones (los contadores solo
-- cambian por triggers/RPC), así que el cambio pasa por esta función.
create or replace function public.eliminar_conversacion_para_mi(p_conversacion_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_taller_id uuid;
begin
  select taller_id into v_taller_id
  from public.conversaciones where id = p_conversacion_id;

  if v_taller_id is not null and public.es_miembro(v_taller_id) then
    update public.conversaciones
    set borrado_taller_at = now(), no_leidos_taller = 0
    where id = p_conversacion_id;
  elsif public.es_mi_conversacion(p_conversacion_id) then
    update public.conversaciones
    set borrado_cliente_at = now(), no_leidos_cliente = 0
    where id = p_conversacion_id;
  else
    raise exception 'No tienes acceso a esta conversación' using errcode = '42501';
  end if;
end;
$$;

revoke execute on function public.eliminar_conversacion_para_mi(uuid) from anon, public;
grant execute on function public.eliminar_conversacion_para_mi(uuid) to authenticated, service_role;

commit;
