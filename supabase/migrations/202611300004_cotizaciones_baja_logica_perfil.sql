-- Don Guerra: correcciones para cumplir el documento "Pantallas obligatorias".
-- Ejecutar DESPUÉS de 202611300001, 202611300002 y 202611300003.
-- Es seguro correrla más de una vez. No borra tablas, cuentas ni pedidos.

------------------------------------------------------------------------------
-- 1) PERFILES: teléfono, activo/inactivo y registro público siempre "cliente"
------------------------------------------------------------------------------
alter table public.perfiles add column if not exists telefono text;
alter table public.perfiles add column if not exists activo boolean not null default true;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.perfiles (id, nombre, correo, rol, telefono)
  values (
    new.id,
    coalesce(nullif(btrim(new.raw_user_meta_data->>'nombre'), ''), split_part(new.email, '@', 1)),
    new.email,
    'cliente',
    nullif(btrim(new.raw_user_meta_data->>'telefono'), '')
  );
  return new;
end;
$$;

-- El usuario edita SOLO su nombre y teléfono (nunca su rol ni su estado).
create or replace function public.dg_actualizar_mi_perfil(p_nombre text, p_telefono text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'Se requiere iniciar sesión';
  end if;
  if p_nombre is null or length(btrim(p_nombre)) < 3 then
    raise exception 'El nombre debe tener al menos 3 caracteres';
  end if;
  if nullif(btrim(coalesce(p_telefono, '')), '') is not null
     and btrim(p_telefono) !~ '^[0-9]{10}$' then
    raise exception 'El teléfono debe tener 10 dígitos';
  end if;
  update public.perfiles
     set nombre = btrim(p_nombre),
         telefono = nullif(btrim(coalesce(p_telefono, '')), '')
   where id = auth.uid();
end;
$$;
revoke all on function public.dg_actualizar_mi_perfil(text, text) from public, anon;
grant execute on function public.dg_actualizar_mi_perfil(text, text) to authenticated;

-- Administración: cambiar rol y activar/desactivar cuentas de OTROS usuarios.
create or replace function public.dg_admin_actualizar_usuario(p_id uuid, p_rol text, p_activo boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if public.mi_rol() is distinct from 'admin' then
    raise exception 'Solo un administrador puede modificar usuarios';
  end if;
  if p_id = auth.uid() then
    raise exception 'No puedes modificar tu propia cuenta desde aquí';
  end if;
  if p_rol not in ('admin', 'artesano', 'cliente') then
    raise exception 'Rol no válido';
  end if;
  update public.perfiles set rol = p_rol, activo = coalesce(p_activo, true) where id = p_id;
  if not found then
    raise exception 'Usuario no encontrado';
  end if;
end;
$$;
revoke all on function public.dg_admin_actualizar_usuario(uuid, text, boolean) from public, anon;
grant execute on function public.dg_admin_actualizar_usuario(uuid, text, boolean) to authenticated;

------------------------------------------------------------------------------
-- 2) PRODUCTOS: baja lógica (se ocultan, no se borran) para conservar historial
------------------------------------------------------------------------------
alter table public.productos add column if not exists activo boolean not null default true;

drop policy if exists "catalogo visible" on public.productos;
create policy "catalogo visible" on public.productos
  for select to anon, authenticated using (activo);
-- La política "admin administra productos" (for all) deja al admin ver todo.

------------------------------------------------------------------------------
-- 3) PEDIDOS: cotización, fecha deseada, producto, precio unitario y "cancelado"
------------------------------------------------------------------------------
alter table public.pedidos add column if not exists id_producto bigint;
alter table public.pedidos add column if not exists fecha_deseada date;
alter table public.pedidos add column if not exists precio_unitario numeric(10,2);
alter table public.pedidos add column if not exists cotizacion text not null default 'no_aplica';

alter table public.pedidos drop constraint if exists pedidos_cotizacion_check;
alter table public.pedidos add constraint pedidos_cotizacion_check
  check (cotizacion in ('no_aplica', 'pendiente', 'cotizada', 'aceptada', 'rechazada'));

-- Datos existentes: los personalizados con precio ya se consideran aceptados.
update public.pedidos
   set cotizacion = case when total > 0 then 'aceptada' else 'pendiente' end
 where personalizacion is not null and cotizacion = 'no_aplica';
update public.pedidos set fecha_deseada = fecha_entrega
 where personalizacion is not null and fecha_deseada is null;
update public.pedidos set precio_unitario = round(total / cantidad, 2)
 where precio_unitario is null and cantidad > 0 and total > 0;

-- Valor "cancelado" para el estado: funciona si estado es enum o texto con CHECK.
do $$
declare
  v_tipo text;
  v_udt text;
  r record;
begin
  select data_type, udt_name into v_tipo, v_udt
    from information_schema.columns
   where table_schema = 'public' and table_name = 'pedidos' and column_name = 'estado';

  if v_tipo = 'USER-DEFINED' then
    execute format('alter type public.%I add value if not exists %L', v_udt, 'cancelado');
  else
    for r in
      select c.conname
        from pg_constraint c
       where c.conrelid = 'public.pedidos'::regclass
         and c.contype = 'c'
         and pg_get_constraintdef(c.oid) ilike '%estado%'
         and pg_get_constraintdef(c.oid) not ilike '%cotizacion%'
    loop
      execute format('alter table public.pedidos drop constraint %I', r.conname);
    end loop;
    alter table public.pedidos add constraint pedidos_estado_check
      check (estado in ('solicitado', 'enElaboracion', 'terminado', 'entregado', 'cancelado'));
  end if;
end;
$$;

------------------------------------------------------------------------------
-- 4) REGLAS DE NEGOCIO en el servidor
------------------------------------------------------------------------------
-- 4.1 Transiciones de estado válidas, personalización aprobada antes de elaborar
--     y precio unitario derivado del total.
create or replace function public.dg_pedido_antes_update()
returns trigger
language plpgsql
as $$
declare
  v_old text := old.estado::text;
  v_new text := new.estado::text;
begin
  if v_new is distinct from v_old then
    if not (
         (v_old = 'solicitado'    and v_new in ('enElaboracion', 'cancelado'))
      or (v_old = 'enElaboracion' and v_new in ('terminado', 'cancelado'))
      or (v_old = 'terminado'     and v_new = 'entregado')
    ) then
      raise exception 'Cambio de estado no permitido: % -> %', v_old, v_new;
    end if;
    if v_new = 'enElaboracion' and new.personalizacion is not null
       and new.cotizacion <> 'aceptada' then
      raise exception 'La personalización debe estar aceptada por el cliente antes de elaborarse';
    end if;
  end if;
  if new.total is distinct from old.total and new.cantidad > 0 then
    new.precio_unitario := round(new.total / new.cantidad, 2);
  end if;
  return new;
end;
$$;
drop trigger if exists dg_pedido_antes_update on public.pedidos;
create trigger dg_pedido_antes_update before update on public.pedidos
for each row execute function public.dg_pedido_antes_update();

-- 4.2 Al cancelar, las existencias vuelven al inventario.
create or replace function public.dg_restaurar_stock_cancelado()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.estado::text = 'cancelado' and old.estado::text <> 'cancelado'
     and new.id_producto is not null then
    update public.productos set stock = stock + new.cantidad
     where id_producto = new.id_producto;
  end if;
  return new;
end;
$$;
drop trigger if exists dg_pedido_restaurar_stock on public.pedidos;
create trigger dg_pedido_restaurar_stock after update of estado on public.pedidos
for each row execute function public.dg_restaurar_stock_cancelado();

-- 4.3 El cliente ya NO inserta pedidos directamente (podía fijar total y estado).
--     Solo crea pedidos con las funciones de abajo; el servidor calcula el precio.
drop policy if exists "cliente crea sus pedidos" on public.pedidos;
revoke insert on public.pedidos from authenticated;

-- Pedido de catálogo (reemplaza la versión anterior): rechaza productos
-- desactivados, guarda id_producto y el precio unitario vigente.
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

  select * into v_producto from public.productos
   where id_producto = p_id_producto for update;
  if not found or not v_producto.activo then
    raise exception 'El producto ya no está disponible';
  end if;
  if v_producto.stock < p_cantidad then
    raise exception 'Existencias insuficientes. Disponibles: %', v_producto.stock;
  end if;

  update public.productos set stock = stock - p_cantidad
   where id_producto = p_id_producto;

  insert into public.pedidos (
    id_usuario, id_producto, cliente_nombre, producto, cantidad,
    precio_unitario, total, cotizacion
  ) values (
    v_usuario, p_id_producto,
    coalesce(nullif(btrim(p_cliente_nombre), ''), 'Cliente'),
    v_producto.nombre, p_cantidad,
    v_producto.precio, v_producto.precio * p_cantidad, 'no_aplica'
  ) returning * into v_pedido;

  return to_jsonb(v_pedido);
end;
$$;
revoke all on function public.dg_crear_pedido_catalogo(bigint, integer, text) from public, anon;
grant execute on function public.dg_crear_pedido_catalogo(bigint, integer, text) to authenticated;

-- Pedido personalizado: nace "solicitado", sin precio y con cotización pendiente.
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
  v_pedido public.pedidos%rowtype;
  v_usuario uuid := auth.uid();
begin
  if v_usuario is null then
    raise exception 'Debes iniciar sesión para realizar un pedido';
  end if;
  if p_producto is null or length(btrim(p_producto)) < 3 then
    raise exception 'Escribe el nombre de la pieza';
  end if;
  if p_cantidad is null or p_cantidad < 1 or p_cantidad > 50 then
    raise exception 'La cantidad debe estar entre 1 y 50';
  end if;
  if p_descripcion is null or length(btrim(p_descripcion)) < 10 or length(p_descripcion) > 200 then
    raise exception 'La descripción debe tener entre 10 y 200 caracteres';
  end if;
  if p_fecha is null or p_fecha <= current_date then
    raise exception 'La fecha deseada debe ser posterior a hoy';
  end if;

  insert into public.pedidos (
    id_usuario, cliente_nombre, producto, cantidad, total,
    color_diseno, personalizacion, fecha_deseada, cotizacion
  ) values (
    v_usuario, coalesce(nullif(btrim(p_cliente_nombre), ''), 'Cliente'),
    btrim(p_producto), p_cantidad, 0,
    p_color, btrim(p_descripcion), p_fecha, 'pendiente'
  ) returning * into v_pedido;

  return to_jsonb(v_pedido);
end;
$$;
revoke all on function public.dg_crear_pedido_personalizado(text, integer, text, text, date, text) from public, anon;
grant execute on function public.dg_crear_pedido_personalizado(text, integer, text, text, date, text) to authenticated;

-- El cliente cancela SU pedido mientras siga en "solicitado".
create or replace function public.dg_cancelar_pedido(p_id bigint)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v public.pedidos%rowtype;
begin
  select * into v from public.pedidos
   where id_pedido = p_id and id_usuario = auth.uid() for update;
  if not found then
    raise exception 'Pedido no encontrado';
  end if;
  if v.estado::text <> 'solicitado' then
    raise exception 'Solo puedes cancelar pedidos que aún no están en elaboración';
  end if;
  update public.pedidos
     set estado = 'cancelado',
         cotizacion = case when v.cotizacion in ('pendiente', 'cotizada')
                           then 'rechazada' else v.cotizacion end
   where id_pedido = p_id;
end;
$$;
revoke all on function public.dg_cancelar_pedido(bigint) from public, anon;
grant execute on function public.dg_cancelar_pedido(bigint) to authenticated;

-- El cliente acepta o rechaza la cotización de SU pedido personalizado.
create or replace function public.dg_responder_cotizacion(p_id bigint, p_acepta boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v public.pedidos%rowtype;
begin
  select * into v from public.pedidos
   where id_pedido = p_id and id_usuario = auth.uid() for update;
  if not found then
    raise exception 'Pedido no encontrado';
  end if;
  if v.cotizacion <> 'cotizada' then
    raise exception 'No hay una cotización pendiente de tu respuesta';
  end if;
  if p_acepta then
    update public.pedidos set cotizacion = 'aceptada' where id_pedido = p_id;
  else
    update public.pedidos set cotizacion = 'rechazada', estado = 'cancelado'
     where id_pedido = p_id;
  end if;
end;
$$;
revoke all on function public.dg_responder_cotizacion(bigint, boolean) from public, anon;
grant execute on function public.dg_responder_cotizacion(bigint, boolean) to authenticated;

------------------------------------------------------------------------------
-- 5) NOTIFICACIONES con mensajes legibles y aviso de cotización
------------------------------------------------------------------------------
create or replace function public.dg_aviso_pedido_nuevo()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.notificaciones(usuario_id, titulo, mensaje, tipo, referencia_id)
  select id,
         case when new.personalizacion is not null then 'Nuevo pedido personalizado' else 'Nuevo pedido' end,
         'Se recibió el pedido #DG-' || new.id_pedido::text || ' de ' || coalesce(new.producto, 'un producto') || '.',
         'pedido_nuevo', new.id_pedido::text
    from public.perfiles where rol in ('admin', 'artesano');
  return new;
end $$;

create or replace function public.dg_aviso_estado_pedido()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.estado is distinct from old.estado then
    perform public.dg_crear_notificacion(
      new.id_usuario,
      'Actualización de tu pedido',
      'Tu pedido #DG-' || new.id_pedido::text || ' ahora está: ' ||
        case new.estado::text
          when 'solicitado'    then 'Solicitud recibida'
          when 'enElaboracion' then 'En elaboración'
          when 'terminado'     then 'Terminado'
          when 'entregado'     then 'Entregado'
          when 'cancelado'     then 'Cancelado'
          else new.estado::text
        end || '.',
      'pedido_estado', new.id_pedido::text
    );
  end if;
  return new;
end $$;

create or replace function public.dg_aviso_cotizacion()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.cotizacion is not distinct from old.cotizacion then
    return new;
  end if;

  if new.cotizacion = 'cotizada' then
    perform public.dg_crear_notificacion(
      new.id_usuario,
      'Tu cotización está lista',
      'Revisa la cotización del pedido #DG-' || new.id_pedido::text || ' y confirma si la aceptas.',
      'cotizacion', new.id_pedido::text
    );
  elsif new.cotizacion in ('aceptada', 'rechazada')
        and auth.uid() is not distinct from new.id_usuario then
    -- La respuesta la dio el cliente: avisar al taller y a administración.
    insert into public.notificaciones(usuario_id, titulo, mensaje, tipo, referencia_id)
    select id,
           case when new.cotizacion = 'aceptada' then 'Cotización aceptada' else 'Cotización rechazada' end,
           coalesce(new.cliente_nombre, 'El cliente') ||
             case when new.cotizacion = 'aceptada' then ' aceptó' else ' rechazó' end ||
             ' la cotización del pedido #DG-' || new.id_pedido::text || '.',
           'cotizacion', new.id_pedido::text
      from public.perfiles where rol in ('admin', 'artesano');
  end if;
  return new;
end $$;
drop trigger if exists dg_pedido_cotizacion_notificacion on public.pedidos;
create trigger dg_pedido_cotizacion_notificacion after update of cotizacion on public.pedidos
for each row execute function public.dg_aviso_cotizacion();
