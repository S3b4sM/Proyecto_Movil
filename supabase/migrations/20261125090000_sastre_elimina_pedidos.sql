-- El sastre también puede eliminar pedidos, pero solo los que aún no
-- están terminados (Pendiente o En proceso). Los terminados o entregados
-- ya tienen su ingreso registrado en finanzas: solo admin y recepción
-- los gestionan (política "pedidos: admin o recepción elimina").
begin;

drop policy if exists "pedidos: el sastre elimina los no terminados" on public.pedidos;
create policy "pedidos: el sastre elimina los no terminados"
  on public.pedidos for delete to authenticated
  using (
    public.es_miembro(taller_id, array['tailor']::public.app_role[])
    and estado in ('Pendiente', 'En proceso')
  );

commit;
