begin;
CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_taller_id uuid;
begin
  insert into public.profiles (id, full_name, email, phone, city)
  values (
    new.id,
    coalesce(nullif(trim(meta ->> 'full_name'), ''), split_part(new.email, '@', 1)),
    new.email,
    nullif(trim(meta ->> 'phone'), ''),
    nullif(trim(meta ->> 'city'), '')
  );

  if nullif(trim(meta ->> 'taller_name'), '') is not null then
    insert into public.talleres (owner_id, name, specialty, address, phone, years_experience, latitude, longitude)
    values (
      new.id,
      trim(meta ->> 'taller_name'),
      nullif(trim(meta ->> 'specialty'), ''),
      nullif(trim(meta ->> 'address'), ''),
      nullif(trim(meta ->> 'phone'), ''),
      greatest(coalesce((meta ->> 'years_experience')::integer, 0), 0),
      (meta ->> 'latitude')::double precision,
      (meta ->> 'longitude')::double precision
    )
    returning id into v_taller_id;

    insert into public.taller_members (taller_id, user_id, role)
    values (v_taller_id, new.id, 'admin');
  end if;

  -- Si el correo ya viene confirmado, enlazar clientes existentes
  if new.email_confirmed_at is not null then
    update public.clientes
    set perfil_id = new.id
    where perfil_id is null and lower(email) = lower(new.email);
  end if;

  return new;
end;
$function$
;

-- Recuperar solo coordenadas omitidas, sin modificar ubicaciones existentes.
update public.talleres t
set latitude = (u.raw_user_meta_data ->> 'latitude')::double precision,
    longitude = (u.raw_user_meta_data ->> 'longitude')::double precision
from auth.users u
where u.id = t.owner_id
  and t.latitude is null and t.longitude is null
  and jsonb_typeof(u.raw_user_meta_data -> 'latitude') = 'number'
  and jsonb_typeof(u.raw_user_meta_data -> 'longitude') = 'number'
  and (u.raw_user_meta_data ->> 'latitude')::double precision between -90 and 90
  and (u.raw_user_meta_data ->> 'longitude')::double precision between -180 and 180;
commit;
