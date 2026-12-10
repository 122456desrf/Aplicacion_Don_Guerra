# Don Guerra

## 1. Descripción

**Don Guerra** es una aplicación desarrollada en Flutter para una tienda de cerámica artesanal. Permite consultar productos, realizar pedidos sencillos o personalizados y dar seguimiento a su elaboración. La información de usuarios, productos y pedidos se almacena en Supabase.

## 2. Tipos de usuario y dashboards

| Tipo de usuario | Dashboard | Funciones principales |
|---|---|---|
| **Administrador** | Resumen, Pedidos, Productos y Usuarios | Ve indicadores y avisos (pedidos nuevos, personalizados por cotizar, entregas próximas, productos agotados); filtra pedidos por estado y fecha; cotiza personalizaciones; crea/edita y desactiva productos; cambia rol, activa/desactiva y elimina cuentas. |
| **Artesano** | Resumen y Pedidos | Consulta pedidos, cotiza personalizaciones y actualiza estado, fecha estimada y notas. |
| **Cliente** | Inicio, Catálogo, Pedidos y Perfil | Consulta el catálogo (búsqueda, categoría y disponibilidad), pide piezas de catálogo o personalizadas, acepta/rechaza cotizaciones, cancela pedidos en "solicitado", recibe notificaciones y edita su perfil y contraseña. |

Las cuentas creadas desde el formulario público se registran como **cliente**. Los roles de artesano y administrador se asignan de manera controlada desde Supabase.

## 3. Manejo de estado

Se utiliza **Provider** con `ChangeNotifier` y tres proveedores principales:

- `AutenticacionProvider`: sesión, perfil, rol y administración de usuarios.
- `CatalogoProvider`: consulta, alta, edición y baja lógica (desactivar/reactivar) de productos.
- `PedidosProvider`: creación, consulta, cancelación, cotización y actualización de pedidos.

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

- Ejecuta en **Supabase > SQL Editor**, una sola vez y en este orden: `202611300001_ajustes_don_guerra.sql`, `202611300002_notificaciones_push.sql`, `202611300003_catalogo_pedidos_atomicos.sql` y **`202611300004_cotizaciones_baja_logica_perfil.sql`** (cotización de personalizados, baja lógica, estado "cancelado", teléfono y reglas de negocio en el servidor). No vuelvas a correr la 0003 después de la 0004.
- Despliega la función `admin-delete-user` siguiendo `supabase/README.md`.
- Crea las cuentas de prueba en **Authentication > Users** y asigna sus roles en `public.perfiles`.

## 4.1 Reglas de negocio y seguridad

- Las contraseñas las guarda **Supabase Auth como hash (bcrypt)**; la app nunca las almacena ni las muestra.
- El registro público crea siempre **clientes**; artesano y administrador se asignan desde la administración.
- Cada cliente solo ve sus propios pedidos y notificaciones (RLS en Supabase).
- Los pedidos **no se insertan desde el celular**: se crean con funciones del servidor que calculan el total, fuerzan el estado inicial y descuentan el inventario en una sola transacción.
- Estados válidos: solicitado → en elaboración → terminado → entregado; se puede cancelar mientras esté solicitado o en elaboración. El servidor rechaza cualquier otra transición.
- Pedido personalizado: el cliente lo solicita (sin precio) → el taller revisa, pone precio y comentario (o rechaza) → el cliente acepta o rechaza → solo entonces puede pasar a elaboración.
- Al cancelar un pedido de catálogo, las existencias regresan al inventario.
- Ventas del periodo = suma de los pedidos **terminados y entregados** (no cuentan cancelados ni pendientes).
- Productos: baja lógica (`activo = false`); se ocultan del catálogo pero los pedidos históricos se conservan.
- `fecha_deseada` es la que pide el cliente; `fecha_entrega` es la estimada que fija el taller.
- Los pagos están fuera del alcance de esta versión (no se cobra dentro de la app).

## 5. Demostración en vivo

Completar esta sección después de realizar la demostración en el dispositivo físico o emulador.

- **Dispositivo o emulador:** [ Dispositivo Motorola ]
- **Fecha de demostración:** [ 9 de diciembre ]
- **Modalidad:** [ Presencial ]
- **Resultado:** [Indicar que la aplicación inició y qué flujos se demostraron]

## 6. Evidencias (capturas de pantalla)

### Inicio y autenticación

#### 01 Splashscreen
<img src = "screenshots/01-splash.png" width = "250">

#### 02 Inicio de sesión
<img src = "screenshots/02-login.png" width = "250">

#### 03 Registro
<img src = "screenshots/03-registro.png" width = "250">

### Dashboards

#### 04 Dashboard administrador
<img src = "screenshots/04-dashboard-admin.jpeg" width = "250">

#### 05 Dashboard artesano
<img src = "screenshots/05-dashboard-artesano.png" width = "250">

#### 06 Dashboard cliente
<img src = "screenshots/06-dashboard-cliente.png" width = "250">

### Listas y estado vacío

#### 07 Catálogo
<img src = "screenshots/07-lista-principal.png" width = "250">

#### 08 Lista de pedidos
<img src = "screenshots/08-lista-detalle.png" width = "250">

#### 09 Estado vacío
<img src = "screenshots/09-lista-vacia.png" width = "250">

### Formularios

#### 10 Formulario de pedido del cliente
<img src = "screenshots/10-formulario-cliente.png" width = "250">

#### 11 Formulario de actualización del artesano
<img src = "screenshots/11-formulario-artesano.png" width = "250">

#### 12 Formulario de producto del administrador
<img src = "screenshots/12-formulario-admin.png" width = "250">


### Evidencias
![13 Publicación de la App](screenshots/app_publicada.png)


### 14 Carta Firmada
| Página 1 | Página 2 |
| :---: | :---: |
| <img src="screenshots/Carta1.jpeg" width="400"> | <img src="screenshots/Carta2.jpeg" width="400"> |

### Descarga la App
Haz clic en el siguiente enlace para obtener el instalador:
**[Descargar APK (Android)](https://erika-pachuca.itch.io/don-guerra)**

### Video del cliente y explicación de código
[Ver documentación en Drive](https://drive.google.com/drive/folders/1JbHOb6V4SAQG1-defzqoVbYOZODue0fd?usp=sharing)

### Explicación del Código de la App
[![Explicación Código de App](https://youtu.be/xiKxKAX7HcA)](https://youtu.be/xiKxKAX7HcA)

### Vista del Cliente
[![Demo Cliente](https://youtube.com/shorts/rAROEPvbB6M?feature=share)](https://youtube.com/shorts/rAROEPvbB6M?feature=share)


### Encuesta
[Ver documentación en Drive](https://docs.google.com/forms/d/1BdJRniKI-7aI9h3wwp6iOB6cNJC1ULXQ3Kp_xh8CweE/edit#responses)


## 7. Notificaciones push Android
El proyecto incluye integración preparada con Firebase Cloud Messaging y Supabase: registro del token Android, campanita en los tres dashboards, historial de notificaciones y función de envío del lado del servidor.

**Configuración obligatoria:** sigue todos los pasos de `supabase/NOTIFICACIONES_ANDROID.md`. En particular, crea tu proyecto Firebase, ejecuta `flutterfire configure --platforms=android`, ejecuta la migración SQL nueva, configura los secretos de Supabase y crea el Database Webhook. Sin esos pasos externos, las notificaciones push no se enviarán todavía.
