# Don Guerra

## 1. Descripción

**Don Guerra** es una aplicación desarrollada en Flutter para una tienda de cerámica artesanal. Permite consultar productos, realizar pedidos sencillos o personalizados y dar seguimiento a su elaboración. La información de usuarios, productos y pedidos se almacena en Supabase.

## 2. Tipos de usuario y dashboards

| Tipo de usuario | Dashboard | Funciones principales |
|---|---|---|
| **Administrador** | Resumen, Productos y Usuarios | Consulta indicadores, agrega/edita/elimina productos y elimina cuentas de clientes o artesanos. |
| **Artesano** | Resumen y Pedidos | Consulta pedidos y actualiza su estado, fecha estimada y notas. |
| **Cliente** | Inicio, Catálogo, Pedidos y Perfil | Consulta el catálogo, realiza pedidos y revisa su seguimiento. |

Las cuentas creadas desde el formulario público se registran como **cliente**. Los roles de artesano y administrador se asignan de manera controlada desde Supabase.

## 3. Manejo de estado

Se utiliza **Provider** con `ChangeNotifier` y tres proveedores principales:

- `AutenticacionProvider`: sesión, perfil, rol y administración de usuarios.
- `CatalogoProvider`: consulta, alta, edición, eliminación de productos y descuento de existencias.
- `PedidosProvider`: creación, consulta y actualización de pedidos.

Provider permite compartir el estado entre pantallas y notificar cambios. Los datos persistentes se guardan en Supabase; los proveedores mantienen en memoria los datos necesarios mientras se utiliza la aplicación.

## 4. Cómo ejecutar la aplicación

### Requisitos

- Flutter SDK compatible con la versión indicada en `pubspec.yaml`.
- Android Studio o Visual Studio Code con las herramientas de Flutter.
- Un emulador Android o un dispositivo físico con depuración habilitada.
- El proyecto Supabase configurado con las tablas y políticas descritas en `supabase/migrations/`.

### Pasos

1. Descarga o clona el proyecto y abre la carpeta `V4. don_guerra_app`.
2. Instala dependencias:

   ```bash
   flutter pub get
   ```

3. Ejecuta la aplicación en el dispositivo o emulador:

   ```bash
   flutter run
   ```

La URL y la clave publicable del proyecto Supabase se configuran en `lib/main.dart`. La clave publicable está diseñada para utilizarse en el cliente; nunca agregues una clave `service_role` al código Flutter.

### Configuración adicional de Supabase

- Ejecuta en **Supabase > SQL Editor**, en este orden, `202611300001_ajustes_don_guerra.sql` y `202611300003_catalogo_pedidos_atomicos.sql`. La migración `202611300002_notificaciones_push.sql` es adicional para notificaciones.
- Despliega la función `admin-delete-user` siguiendo `supabase/README.md`.
- Crea las cuentas de prueba en **Authentication > Users** y asigna sus roles en `public.perfiles`.

## 5. Demostración en vivo

Completar esta sección después de realizar la demostración en el dispositivo físico o emulador.

- **Dispositivo o emulador:** [Escribir modelo o nombre]
- **Fecha de demostración:** [Escribir fecha]
- **Modalidad:** [Presencial / En línea]
- **Resultado:** [Indicar que la aplicación inició y qué flujos se demostraron]

## 6. Evidencias (capturas de pantalla)

Guardar las imágenes dentro de la carpeta `screenshots/` con estos nombres. Las capturas deben corresponder a la aplicación ejecutándose, no a imágenes de diseño.

### Inicio y autenticación

![01 Splashscreen](screenshots/01-splash.png)

![02 Inicio de sesión](screenshots/02-login.png)

![03 Registro](screenshots/03-registro.png)

### Dashboards

![04 Dashboard administrador](screenshots/04-dashboard-admin.png)

![05 Dashboard artesano](screenshots/05-dashboard-artesano.png)

![06 Dashboard cliente](screenshots/06-dashboard-cliente.png)

### Listas y estado vacío

![07 Catálogo](screenshots/07-lista-principal.png)

![08 Lista de pedidos](screenshots/08-lista-detalle.png)

![09 Estado vacío](screenshots/09-lista-vacia.png)

### Formularios

![10 Formulario de pedido del cliente](screenshots/10-formulario-cliente.png)

![11 Formulario de actualización del artesano](screenshots/11-formulario-artesano.png)

![12 Formulario de producto del administrador](screenshots/12-formulario-admin.png)

### Evidencia de ejecución y navegación

![13 Aplicación en dispositivo físico o emulador](screenshots/13-dispositivo.png)

![14 Flujo de navegación entre pantallas](screenshots/14-flujo-navegacion.png)

## 7. Notificaciones push Android
El proyecto incluye integración preparada con Firebase Cloud Messaging y Supabase: registro del token Android, campanita en los tres dashboards, historial de notificaciones y función de envío del lado del servidor.

**Configuración obligatoria:** sigue todos los pasos de `supabase/NOTIFICACIONES_ANDROID.md`. En particular, crea tu proyecto Firebase, ejecuta `flutterfire configure --platforms=android`, ejecuta la migración SQL nueva, configura los secretos de Supabase y crea el Database Webhook. Sin esos pasos externos, las notificaciones push no se enviarán todavía.
