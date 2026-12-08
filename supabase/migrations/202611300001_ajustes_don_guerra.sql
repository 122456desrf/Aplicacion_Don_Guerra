-- Ajustes para el proyecto Don Guerra en el nuevo Supabase.
-- Ejecutar una sola vez en Supabase > SQL Editor.
-- No elimina tablas, cuentas ni productos existentes.

-- 1) La app muestra el nombre del cliente en las listas de pedidos.
-- La tabla original no incluía esta columna, aunque Flutter la utiliza.
alter table public.pedidos
  add column if not exists cliente_nombre text;

update public.pedidos p
set cliente_nombre = pf.nombre
from public.perfiles pf
where pf.id = p.id_usuario
  and (p.cliente_nombre is null or btrim(p.cliente_nombre) = '');


-- 1.1) Conservar el historial de pedidos si se elimina una cuenta.
-- El pedido queda sin usuario asociado, pero conserva sus datos comerciales.
do $$
declare
  fk_name text;
begin
  select c.conname into fk_name
  from pg_constraint c
  where c.conrelid = 'public.pedidos'::regclass
    and c.confrelid = 'public.perfiles'::regclass
    and c.contype = 'f'
    and pg_get_constraintdef(c.oid) like '%(id_usuario)%'
  limit 1;

  if fk_name is not null then
    execute format('alter table public.pedidos drop constraint %I', fk_name);
  end if;

  alter table public.pedidos alter column id_usuario drop not null;
  alter table public.pedidos
    add constraint pedidos_id_usuario_fkey
    foreign key (id_usuario) references public.perfiles(id) on delete set null;
end;
$$;

-- 2) Reemplazar la función de descuento de stock con el nombre de parámetro
-- que utiliza Flutter (p_cantidad) y validar cantidades positivas.
create or replace function public.descontar_stock(p_id bigint, p_cantidad integer)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'Se requiere iniciar sesión';
  end if;

  if p_cantidad is null or p_cantidad <= 0 then
    raise exception 'La cantidad debe ser mayor que cero';
  end if;

  update public.productos
     set stock = stock - p_cantidad
   where id_producto = p_id
     and stock >= p_cantidad;

  if not found then
    raise exception 'Producto inexistente o stock insuficiente';
  end if;
end;
$$;

revoke all on function public.descontar_stock(bigint, integer) from public;
revoke all on function public.descontar_stock(bigint, integer) from anon;
grant execute on function public.descontar_stock(bigint, integer) to authenticated;

-- 3) Asegurar que el registro público siempre cree clientes.
-- Los roles artesano/admin se asignan desde el panel de Supabase o por un
-- procedimiento administrativo protegido, nunca desde el formulario público.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.perfiles (id, nombre, correo, rol)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'nombre', split_part(new.email, '@', 1)),
    new.email,
    'cliente'
  );
  return new;
end;
$$;

-- 4) Permitir que admin y artesano consulten perfiles para identificar
-- clientes en pedidos. Si la política ya existe, no se duplica.
do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'perfiles'
      and policyname = 'staff ve perfiles'
  ) then
    create policy "staff ve perfiles" on public.perfiles
      for select using (public.mi_rol() in ('admin', 'artesano'));
  end if;
end;
$$;
