-- =====================================================================
-- Fotos del chat privadas
-- =====================================================================
-- Ejecutar una vez, después de 20261117090000_chat_eliminar_para_mi.sql:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
-- Se puede ejecutar más de una vez sin errores. No borra datos.
--
-- Antes el bucket chat_fotos era público: cualquiera con el enlace de una
-- foto podía verla sin iniciar sesión. Ahora es privado y solo pueden
-- verlas quienes participan en la conversación (el personal del taller y
-- el cliente). La app las muestra con enlaces firmados que duran 1 hora.
--
-- Las fotos ya enviadas siguen funcionando: la app firma la misma ruta.
-- =====================================================================

begin;

update storage.buckets set public = false where id = 'chat_fotos';

-- ¿El usuario participa en la conversación de la carpeta "<id>/..."?
-- Si la carpeta no es un uuid válido devuelve false en vez de lanzar un
-- error de conversión (que rompería la lectura de todo el bucket).
create or replace function public.puedo_usar_carpeta_chat(p_nombre text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_carpeta text := (storage.foldername(p_nombre))[1];
begin
  if v_carpeta is null
     or v_carpeta !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return false;
  end if;
  return public.puedo_usar_conversacion(v_carpeta::uuid);
end;
$$;

revoke execute on function public.puedo_usar_carpeta_chat(text) from anon, public;
grant execute on function public.puedo_usar_carpeta_chat(text) to authenticated, service_role;

-- Leer (y por tanto firmar enlaces): solo quien participa en la
-- conversación de la carpeta "<conversacion_id>/..."
drop policy if exists "chat_fotos: los participantes ven" on storage.objects;
create policy "chat_fotos: los participantes ven"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'chat_fotos'
    and public.puedo_usar_carpeta_chat(name)
  );

-- Subir: misma regla, con la verificación segura de la carpeta.
drop policy if exists "chat_fotos: los participantes suben" on storage.objects;
create policy "chat_fotos: los participantes suben"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'chat_fotos'
    and public.puedo_usar_carpeta_chat(name)
  );

commit;
