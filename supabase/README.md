# Configuración de Supabase para Don Guerra

1. En Supabase, abre **SQL Editor** y ejecuta, en este orden, `migrations/202611300001_ajustes_don_guerra.sql` y `migrations/202611300003_catalogo_pedidos_atomicos.sql`. La segunda habilita lectura pública del catálogo, administración de productos por admin, políticas de pedidos y creación atómica de pedidos de catálogo con descuento de stock.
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
