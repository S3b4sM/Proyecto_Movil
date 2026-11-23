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

-- Leer (y por tanto firmar enlaces): solo quien participa en la
-- conversación de la carpeta "<conversacion_id>/..."
drop policy if exists "chat_fotos: los participantes ven" on storage.objects;
create policy "chat_fotos: los participantes ven"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'chat_fotos'
    and public.puedo_usar_conversacion(((storage.foldername(name))[1])::uuid)
  );

commit;
