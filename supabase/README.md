# Configuración de Supabase para Don Guerra

1. En Supabase, abre **SQL Editor** y ejecuta una sola vez, en este orden: `migrations/202611300001_ajustes_don_guerra.sql`, `202611300002_notificaciones_push.sql`, `202611300003_catalogo_pedidos_atomicos.sql` y `202611300004_cotizaciones_baja_logica_perfil.sql`. La 0003 habilita el catálogo y los pedidos atómicos; la 0004 agrega cotización de personalizados, baja lógica de productos, estado "cancelado", teléfono/activo en perfiles, validación de transiciones de estado y notificaciones legibles. No repitas la 0003 después de la 0004.
2. Vincula la carpeta del proyecto con tu nuevo proyecto y despliega la Edge Function `admin-delete-user` con Supabase CLI:

   ```bash
   supabase link --project-ref mbhbuynbrgjfhzcjbwya
   supabase functions deploy admin-delete-user
   ```

3. La función utiliza los secretos del proyecto que Supabase proporciona en el entorno: `SUPABASE_URL`, `SUPABASE_ANON_KEY` y `SUPABASE_SERVICE_ROLE_KEY`. No copies la clave `service_role` al código Flutter ni la publiques.
4. En `Authentication > Users`, crea las cuentas de prueba. Después asigna los roles desde SQL Editor, por ejemplo:

   ```sql
   update public.perfiles set rol = 'admin' where correo = 'admin@donguerra.com';
   update public.perfiles set rol = 'artesano' where correo = 'artesano@donguerra.com';
   ```

   Sustituye esos correos por los que realmente hayas registrado.

Las cuentas creadas desde el formulario público siempre se registran como `cliente`.


## Reparación del envío de pedidos personalizados

Ejecuta `migrations/202612080002_pedido_personalizado.sql` en Supabase SQL Editor. Esta migración crea el RPC `dg_crear_pedido_personalizado` con los nombres y tipos de parámetros que envía Flutter, guarda la solicitud como `solicitado` y deja la cotización como `pendiente`.
