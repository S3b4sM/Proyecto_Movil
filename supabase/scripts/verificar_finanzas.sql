-- Prueba de integración transaccional: no deja cambios en datos reales.
begin;
do $$
declare
  base public.pedidos%rowtype;
  pedido_prueba uuid := gen_random_uuid();
  ingreso_id uuid;
begin
  select * into base from public.pedidos limit 1;
  if base.id is null then
    raise exception 'Se necesita un pedido existente como referencia para la prueba';
  end if;
  insert into public.pedidos(id,taller_id,cliente_id,prenda_id,estado,precio_total,observaciones)
  values(pedido_prueba,base.taller_id,base.cliente_id,base.prenda_id,'Pendiente',12345.67,'Prueba financiera');
  if exists(select 1 from public.ingresos where pedido_id=pedido_prueba) then
    raise exception 'Un pedido pendiente generó ingreso';
  end if;
  update public.pedidos set estado='Terminado' where id=pedido_prueba;
  select id into ingreso_id from public.ingresos
    where pedido_id=pedido_prueba and monto=12345.67 and concepto like '%Prueba financiera%';
  if ingreso_id is null then raise exception 'Falta ingreso o motivo al terminar'; end if;
  update public.pedidos set estado='Entregado' where id=pedido_prueba;
  update public.pedidos set precio_total=23456.78,observaciones='Motivo corregido' where id=pedido_prueba;
  if (select count(*) from public.ingresos where pedido_id=pedido_prueba) <> 1 then
    raise exception 'Ingreso duplicado';
  end if;
  if not exists(select 1 from public.ingresos where id=ingreso_id and monto=23456.78 and concepto like '%Motivo corregido%') then
    raise exception 'La corrección no se reflejó en el ingreso';
  end if;
  update public.pedidos set estado='En proceso' where id=pedido_prueba;
  update public.pedidos set estado='Terminado' where id=pedido_prueba;
  if (select count(*) from public.ingresos where pedido_id=pedido_prueba) <> 1 then
    raise exception 'Reabrir el pedido duplicó el ingreso';
  end if;
  begin
    delete from public.pedidos where id=pedido_prueba;
    raise exception 'Se permitió borrar un pedido con ingreso';
  exception when foreign_key_violation then null;
  end;
  if has_table_privilege('authenticated','public.ingresos','INSERT') or
     has_table_privilege('authenticated','public.ingresos','UPDATE') or
     has_table_privilege('anon','public.ingresos','SELECT') then
    raise exception 'Permisos financieros incorrectos';
  end if;
  raise notice 'OK: pendiente, terminado, entrega, corrección, reapertura, borrado y permisos';
end;
$$;
rollback;
