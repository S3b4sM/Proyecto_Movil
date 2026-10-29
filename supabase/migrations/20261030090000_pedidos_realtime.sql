-- =====================================================================
-- Pedidos en tiempo real
-- =====================================================================
-- Ejecutar una vez, después de 20261029090000_fichas_medidas.sql:
--   Supabase Dashboard -> SQL Editor -> pegar todo el archivo -> Run
--
-- Agrega la tabla pedidos a la publicación de Supabase Realtime para que
-- la app del cliente se entere al instante cuando el taller cambia el
-- estado, el precio o la fecha de un pedido. Realtime respeta RLS: cada
-- usuario solo recibe los cambios de los pedidos que puede ver.
-- No modifica tablas, datos ni permisos. Se puede ejecutar más de una vez.
-- =====================================================================

begin;

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (select 1 from pg_publication_tables
                   where pubname = 'supabase_realtime' and tablename = 'pedidos') then
      alter publication supabase_realtime add table public.pedidos;
    end if;
  end if;
end $$;

commit;
