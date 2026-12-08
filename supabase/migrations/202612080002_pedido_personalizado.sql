-- Don Guerra: habilita el RPC que utiliza Flutter para enviar pedidos personalizados.
-- Ejecutar en Supabase SQL Editor DESPUÉS de las migraciones anteriores.

create or replace function public.dg_crear_pedido_personalizado(
  p_producto text,
  p_cantidad integer,
  p_color text,
  p_descripcion text,
  p_fecha date,
  p_cliente_nombre text
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_usuario uuid := auth.uid();
  v_pedido public.pedidos%rowtype;
  v_nombre text;
begin
  if v_usuario is null then
    raise exception 'Debes iniciar sesión para enviar una solicitud';
  end if;
  if p_cantidad is null or p_cantidad < 1 or p_cantidad > 50 then
    raise exception 'La cantidad debe estar entre 1 y 50';
  end if;
  if nullif(btrim(coalesce(p_producto, '')), '') is null then
    raise exception 'Indica el nombre de la pieza';
  end if;
  if nullif(btrim(coalesce(p_descripcion, '')), '') is null then
    raise exception 'Describe la personalización';
  end if;
  if p_fecha is null or p_fecha <= current_date then
    raise exception 'La fecha de entrega debe ser posterior a hoy';
  end if;

  select coalesce(nullif(btrim(nombre), ''), nullif(btrim(p_cliente_nombre), ''), 'Cliente')
    into v_nombre
    from public.perfiles
   where id = v_usuario;
  v_nombre := coalesce(v_nombre, nullif(btrim(p_cliente_nombre), ''), 'Cliente');

  insert into public.pedidos (
    id_usuario, cliente_nombre, producto, cantidad, total,
    color_diseno, personalizacion, fecha_deseada, estado, cotizacion
  ) values (
    v_usuario, v_nombre, btrim(p_producto), p_cantidad, 0,
    nullif(btrim(p_color), ''), btrim(p_descripcion), p_fecha,
    'solicitado', 'pendiente'
  ) returning * into v_pedido;

  return to_jsonb(v_pedido);
end;
$$;

revoke all on function public.dg_crear_pedido_personalizado(text, integer, text, text, date, text) from public, anon;
grant execute on function public.dg_crear_pedido_personalizado(text, integer, text, text, date, text) to authenticated;

-- Actualiza el caché de funciones de PostgREST para que Flutter encuentre el RPC.
notify pgrst, 'reload schema';
