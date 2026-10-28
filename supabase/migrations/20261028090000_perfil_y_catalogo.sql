-- =====================================================================
-- Fotos de perfil/portada y catálogo de trabajos del sastre
-- =====================================================================
-- Ejecutar una vez, después de 20261027090000_chat.sql:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
--
-- * profiles.portada_url: foto de portada personal (avatar_url ya existe).
-- * Bucket "perfiles": cada usuario sube solo a su carpeta "<user_id>/".
-- * catalogo_prendas.creado_por: quién subió cada trabajo. El sastre
--   agrega trabajos al catálogo de su taller y edita/elimina los suyos;
--   el admin sigue gestionando todo el catálogo.
-- * Las fotos del catálogo van en "talleres_media/<taller_id>/catalogo/".
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- Perfil: portada
-- ---------------------------------------------------------------------
alter table public.profiles
  add column if not exists portada_url text;


-- ---------------------------------------------------------------------
-- Catálogo: autor de cada trabajo
-- ---------------------------------------------------------------------
alter table public.catalogo_prendas
  add column if not exists creado_por uuid
    references public.profiles (id) on delete set null
    default auth.uid();

-- ¿El usuario actual puede modificar este trabajo del catálogo?
-- Admin del taller: cualquiera. Sastre del taller: solo los suyos.
create or replace function public.puedo_editar_catalogo(
  p_taller_id uuid,
  p_creado_por uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.es_miembro(p_taller_id, array['admin']::public.app_role[])
      or (p_creado_por = auth.uid()
          and public.es_miembro(p_taller_id, array['tailor']::public.app_role[]));
$$;

revoke execute on function public.puedo_editar_catalogo(uuid, uuid) from anon, public;
grant execute on function public.puedo_editar_catalogo(uuid, uuid) to authenticated, service_role;

drop policy if exists "catalogo: el admin crea" on public.catalogo_prendas;
drop policy if exists "catalogo: el admin edita" on public.catalogo_prendas;
drop policy if exists "catalogo: el admin elimina" on public.catalogo_prendas;
drop policy if exists "catalogo: admin o sastre crean" on public.catalogo_prendas;
drop policy if exists "catalogo: admin o autor editan" on public.catalogo_prendas;
drop policy if exists "catalogo: admin o autor eliminan" on public.catalogo_prendas;

-- El admin puede crear a nombre de cualquiera; el sastre, solo a su nombre
create policy "catalogo: admin o sastre crean"
  on public.catalogo_prendas for insert to authenticated
  with check (
    public.es_miembro(taller_id, array['admin']::public.app_role[])
    or (creado_por = auth.uid()
        and public.es_miembro(taller_id, array['tailor']::public.app_role[]))
  );

create policy "catalogo: admin o autor editan"
  on public.catalogo_prendas for update to authenticated
  using (public.puedo_editar_catalogo(taller_id, creado_por))
  with check (public.puedo_editar_catalogo(taller_id, creado_por));

create policy "catalogo: admin o autor eliminan"
  on public.catalogo_prendas for delete to authenticated
  using (public.puedo_editar_catalogo(taller_id, creado_por));


-- ---------------------------------------------------------------------
-- Storage: fotos personales (avatar y portada)
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('perfiles', 'perfiles', true)
on conflict (id) do nothing;

drop policy if exists "perfiles: cada usuario sube a su carpeta" on storage.objects;
create policy "perfiles: cada usuario sube a su carpeta"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'perfiles'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "perfiles: cada usuario borra de su carpeta" on storage.objects;
create policy "perfiles: cada usuario borra de su carpeta"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'perfiles'
    and (storage.foldername(name))[1] = auth.uid()::text
  );


-- ---------------------------------------------------------------------
-- Storage: fotos del catálogo (sastres y admin del taller)
-- ---------------------------------------------------------------------
drop policy if exists "talleres_media: el personal sube al catalogo" on storage.objects;
create policy "talleres_media: el personal sube al catalogo"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'talleres_media'
    and (storage.foldername(name))[2] = 'catalogo'
    and public.es_miembro(
      ((storage.foldername(name))[1])::uuid,
      array['admin', 'tailor']::public.app_role[]
    )
  );

commit;
