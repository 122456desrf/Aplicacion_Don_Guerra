# Notificaciones push Android - Don Guerra

## Qué incluye
- `notificaciones`: historial privado por usuario.
- `dispositivos_push`: tokens FCM por usuario.
- Triggers: nuevo pedido -> administradores y artesanos; cambio de estado -> cliente; nuevo perfil -> administradores.
- `send-push`: Edge Function que envía el aviso por Firebase Cloud Messaging HTTP v1.

## 1. Ejecutar la migración SQL
En Supabase > SQL Editor ejecuta el contenido de `migrations/202611300002_notificaciones_push.sql`, después de los esquemas y ajustes anteriores. No vuelvas a ejecutar los scripts base.

## 2. Crear Firebase
1. Crea un proyecto en https://console.firebase.google.com/.
2. Registra una app Android con el identificador `com.example.don_guerra_app`.
3. Desde la raíz del proyecto ejecuta:

```bash
firebase login
dart pub global activate flutterfire_cli
flutterfire configure --platforms=android
```

4. Selecciona el proyecto Firebase que acabas de crear. FlutterFire generará `lib/firebase_options.dart` y la configuración Android. No escribas ese archivo a mano.

## 3. Instalar dependencias y compilar
Desde la raíz del proyecto:

```bash
flutter pub get
flutter run
```

La app solicitará permiso para mostrar notificaciones al iniciar sesión. El token del dispositivo se guarda asociado al usuario autenticado.

## 4. Preparar credenciales de envío
En Firebase Console > Project settings > Service accounts, genera una clave privada para una cuenta de servicio que tenga permiso para enviar mensajes FCM. Guarda el JSON completo en un lugar privado. **No lo agregues al proyecto Flutter, no lo subas a Git y no lo compartas en el chat.**

En Supabase > Edge Functions > Secrets crea estos secretos:
- `FIREBASE_PROJECT_ID`: ID del proyecto Firebase.
- `FIREBASE_SERVICE_ACCOUNT_JSON`: contenido completo del JSON de cuenta de servicio.
- `PUSH_WEBHOOK_SECRET`: una cadena aleatoria larga que tú generes.

`SUPABASE_URL` y `SUPABASE_SERVICE_ROLE_KEY` están disponibles automáticamente en las Edge Functions del proyecto. Nunca copies la service role key a Flutter.

## 5. Desplegar la Edge Function
Instala/inicia sesión en Supabase CLI, vincula el proyecto y despliega:

```bash
supabase login
supabase link --project-ref mbhbuynbrgjfhzcjbwya
supabase functions deploy send-push --no-verify-jwt
```

La función verifica el encabezado privado `x-webhook-secret`; por eso no acepta llamadas sin ese secreto.

## 6. Crear Database Webhook
En Supabase Dashboard > Database > Webhooks crea un webhook:
- Nombre: `don-guerra-notificaciones-push`.
- Tabla: `public.notificaciones`.
- Evento: `INSERT`.
- Tipo: HTTP Request / POST.
- URL: `https://mbhbuynbrgjfhzcjbwya.supabase.co/functions/v1/send-push`.
- Encabezado adicional: `x-webhook-secret` con exactamente el mismo valor que guardaste en `PUSH_WEBHOOK_SECRET`.
- Content-Type: `application/json`.

Guarda el webhook. Cada fila nueva en `notificaciones` disparará el envío push.

## 7. Prueba
1. Instala la app en un Android físico o emulador con Google Play Services.
2. Inicia sesión y acepta el permiso de notificaciones.
3. Revisa que aparezca una fila para ese usuario en `dispositivos_push`.
4. Crea un pedido de prueba: deben recibir aviso los administradores y artesanos registrados con token.
5. Cambia el estado del pedido: debe recibir aviso el cliente dueño.
6. Prueba con la app en segundo plano y luego cerrada.

## Notas importantes
- El emulador debe usar una imagen que incluya Google Play; un Android físico es preferible.
- Android 13 o superior requiere permiso de notificaciones; la app lo solicita al iniciar sesión.
- Si el usuario deniega el permiso, las notificaciones internas siguen disponibles en la campanita, pero el sistema no mostrará avisos push.
- El envío push depende de que se hayan completado los pasos 1 a 6; agregar los archivos Flutter por sí solo no activa los envíos del servidor.
- La app usa el paquete Android `com.example.don_guerra_app`; si cambias ese identificador, vuelve a ejecutar `flutterfire configure`.
