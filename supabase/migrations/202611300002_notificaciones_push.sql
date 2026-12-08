-- Don Guerra: notificaciones internas + registro de dispositivos Android.
-- Ejecutar DESPUÉS de las migraciones base y ajustes existentes.

create table if not exists public.notificaciones (
  id uuid primary key default gen_random_uuid(),
  usuario_id uuid not null references public.perfiles(id) on delete cascade,
  titulo text not null,
  mensaje text not null,
  tipo text not null default 'general',
  referencia_id text,
  leida boolean not null default false,
  creado_en timestamptz not null default now()
);

create index if not exists idx_notificaciones_usuario_fecha
  on public.notificaciones (usuario_id, creado_en desc);

create table if not exists public.dispositivos_push (
  id uuid primary key default gen_random_uuid(),
  usuario_id uuid not null references public.perfiles(id) on delete cascade,
  token text not null unique,
  plataforma text not null default 'android' check (plataforma = 'android'),
  actualizado_en timestamptz not null default now()
);

create index if not exists idx_dispositivos_push_usuario
  on public.dispositivos_push (usuario_id);

alter table public.notificaciones enable row level security;
alter table public.dispositivos_push enable row level security;

drop policy if exists "usuario ve sus notificaciones" on public.notificaciones;
create policy "usuario ve sus notificaciones" on public.notificaciones
  for select to authenticated using (usuario_id = auth.uid());

drop policy if exists "usuario marca sus notificaciones" on public.notificaciones;
create policy "usuario marca sus notificaciones" on public.notificaciones
  for update to authenticated using (usuario_id = auth.uid())
  with check (usuario_id = auth.uid());

-- El cliente solo puede registrar, consultar y quitar sus propios tokens.
drop policy if exists "usuario gestiona sus dispositivos" on public.dispositivos_push;
create policy "usuario gestiona sus dispositivos" on public.dispositivos_push
  for all to authenticated using (usuario_id = auth.uid())
  with check (usuario_id = auth.uid());

revoke update on public.notificaciones from authenticated;
grant select on public.notificaciones to authenticated;
grant update (leida) on public.notificaciones to authenticated;
grant select, insert, update, delete on public.dispositivos_push to authenticated;

-- Solo funciones internas SECURITY DEFINER insertan notificaciones.
create or replace function public.dg_crear_notificacion(
  p_usuario uuid, p_titulo text, p_mensaje text, p_tipo text, p_referencia text default null
) returns void
language sql security definer set search_path = public as $$
  insert into public.notificaciones(usuario_id, titulo, mensaje, tipo, referencia_id)
  select p_usuario, p_titulo, p_mensaje, p_tipo, p_referencia
  where p_usuario is not null;
$$;
revoke all on function public.dg_crear_notificacion(uuid,text,text,text,text) from public, anon, authenticated;

-- Pedido nuevo: avisar a todos los administradores y artesanos.
create or replace function public.dg_aviso_pedido_nuevo()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.notificaciones(usuario_id, titulo, mensaje, tipo, referencia_id)
  select id, 'Nuevo pedido',
         'Se recibió un pedido ' || new.id_pedido::text || ' de ' || coalesce(new.producto, 'un producto') || '.',
         'pedido_nuevo', new.id_pedido::text
    from public.perfiles where rol in ('admin','artesano');
  return new;
end $$;
drop trigger if exists dg_pedido_nuevo_notificacion on public.pedidos;
create trigger dg_pedido_nuevo_notificacion after insert on public.pedidos
for each row execute function public.dg_aviso_pedido_nuevo();

-- Cambio de estado: avisar al cliente dueño del pedido.
create or replace function public.dg_aviso_estado_pedido()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.estado is distinct from old.estado then
    perform public.dg_crear_notificacion(
      new.id_usuario,
      'Actualización de tu pedido',
      'Tu pedido ' || new.id_pedido::text || ' cambió a: ' || new.estado || '.',
      'pedido_estado', new.id_pedido::text
    );
  end if;
  return new;
end $$;
drop trigger if exists dg_pedido_estado_notificacion on public.pedidos;
create trigger dg_pedido_estado_notificacion after update of estado on public.pedidos
for each row execute function public.dg_aviso_estado_pedido();

-- Nuevo perfil: avisar a los administradores (no se avisa al propio usuario nuevo).
create or replace function public.dg_aviso_nuevo_usuario()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.notificaciones(usuario_id, titulo, mensaje, tipo, referencia_id)
  select id, 'Nuevo registro', 'Se registró una nueva cuenta: ' || new.nombre || '.',
         'usuario_nuevo', new.id::text
    from public.perfiles where rol = 'admin' and id <> new.id;
  return new;
end $$;
drop trigger if exists dg_perfil_nuevo_notificacion on public.perfiles;
create trigger dg_perfil_nuevo_notificacion after insert on public.perfiles
for each row execute function public.dg_aviso_nuevo_usuario();
