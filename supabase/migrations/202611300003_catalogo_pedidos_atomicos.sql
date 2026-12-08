-- Don Guerra: catálogo visible y pedidos de catálogo atómicos.


-- El catálogo es público para consulta; solo admin puede modificarlo.
alter table public.productos enable row level security;
drop policy if exists "catalogo visible" on public.productos;
create policy "catalogo visible" on public.productos
  for select to anon, authenticated using (true);
drop policy if exists "admin administra productos" on public.productos;
create policy "admin administra productos" on public.productos
  for all to authenticated
  using (public.mi_rol() = 'admin')
  with check (public.mi_rol() = 'admin');
grant select on public.productos to anon, authenticated;
grant insert, update, delete on public.productos to authenticated;

-- Pedido + descuento de stock se ejecutan juntos: si algo falla, PostgreSQL
-- revierte ambas operaciones. El precio se obtiene de la tabla, no del móvil.
create or replace function public.dg_crear_pedido_catalogo(
  p_id_producto bigint,
  p_cantidad integer,
  p_cliente_nombre text
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_producto public.productos%rowtype;
  v_pedido public.pedidos%rowtype;
  v_usuario uuid := auth.uid();
begin
  if v_usuario is null then
    raise exception 'Debes iniciar sesión para realizar un pedido';
  end if;
  if p_cantidad is null or p_cantidad <= 0 then
    raise exception 'La cantidad debe ser mayor que cero';
  end if;

  select * into v_producto
    from public.productos
   where id_producto = p_id_producto
   for update;
  if not found then
    raise exception 'El producto ya no existe';
  end if;
  if v_producto.stock < p_cantidad then
    raise exception 'Existencias insuficientes. Disponibles: %', v_producto.stock;
  end if;

  update public.productos
     set stock = stock - p_cantidad
   where id_producto = p_id_producto;

  insert into public.pedidos (
    id_usuario, cliente_nombre, producto, cantidad, total
  ) values (
    v_usuario, coalesce(nullif(btrim(p_cliente_nombre), ''), 'Cliente'),
    v_producto.nombre, p_cantidad, v_producto.precio * p_cantidad
  ) returning * into v_pedido;

  return to_jsonb(v_pedido);
end;
$$;

revoke all on function public.dg_crear_pedido_catalogo(bigint, integer, text) from public, anon;
grant execute on function public.dg_crear_pedido_catalogo(bigint, integer, text) to authenticated;

-- Políticas explícitas de pedidos: el cliente administra los suyos;
-- administrador y artesano pueden consultar/actualizar el trabajo del taller.
alter table public.pedidos enable row level security;
drop policy if exists "cliente crea sus pedidos" on public.pedidos;
create policy "cliente crea sus pedidos" on public.pedidos
  for insert to authenticated
  with check (id_usuario = auth.uid());
drop policy if exists "cliente y equipo consultan pedidos" on public.pedidos;
create policy "cliente y equipo consultan pedidos" on public.pedidos
  for select to authenticated
  using (id_usuario = auth.uid() or public.mi_rol() in ('admin', 'artesano'));
drop policy if exists "equipo actualiza pedidos" on public.pedidos;
create policy "equipo actualiza pedidos" on public.pedidos
  for update to authenticated
  using (public.mi_rol() in ('admin', 'artesano'))
  with check (public.mi_rol() in ('admin', 'artesano'));
grant select, insert, update on public.pedidos to authenticated;
