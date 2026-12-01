import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Maneja el permiso, token FCM y avisos cuando la app está en primer plano.
/// El envío real se realiza desde Supabase Edge Functions, nunca desde el móvil.
class NotificacionesServicio {
  NotificacionesServicio._();
  static final NotificacionesServicio instancia = NotificacionesServicio._();

  final FirebaseMessaging _mensajeria = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _locales =
      FlutterLocalNotificationsPlugin();
  final SupabaseClient _db = Supabase.instance.client;
  static const AndroidNotificationChannel _canal = AndroidNotificationChannel(
    'don_guerra_pedidos',
    'Notificaciones de Don Guerra',
    description: 'Avisos sobre pedidos y actividad de Don Guerra.',
    importance: Importance.high,
  );

  String? _usuarioId;
  bool _inicializado = false;

  Future<void> inicializar() async {
    if (_inicializado) return;

    const ajustesAndroid = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _locales.initialize(
      const InitializationSettings(android: ajustesAndroid),
    );
    await _locales
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_canal);

    FirebaseMessaging.onMessage.listen(_mostrarEnPrimerPlano);
    FirebaseMessaging.onBackgroundMessage(manejarMensajeEnSegundoPlano);

    _mensajeria.onTokenRefresh.listen((token) async {
      final uid = _usuarioId;
      if (uid != null) await _guardarToken(uid, token);
    });

    _inicializado = true;
  }

  Future<void> registrarDispositivo(String usuarioId) async {
    await inicializar();
    _usuarioId = usuarioId;

    final permiso = await _mensajeria.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (permiso.authorizationStatus == AuthorizationStatus.denied) {
      debugPrint('El usuario no autorizó las notificaciones.');
      return;
    }

    final token = await _mensajeria.getToken();
    if (token != null && token.isNotEmpty) {
      await _guardarToken(usuarioId, token);
    }
  }

  Future<void> _guardarToken(String usuarioId, String token) async {
    await _db.from('dispositivos_push').upsert({
      'usuario_id': usuarioId,
      'token': token,
      'plataforma': 'android',
      'actualizado_en': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'token');
  }

  Future<void> quitarDispositivo() async {
    final token = await _mensajeria.getToken();
    if (token != null) {
      await _db.from('dispositivos_push').delete().eq('token', token);
      await _mensajeria.deleteToken();
    }
    _usuarioId = null;
  }

  Future<void> _mostrarEnPrimerPlano(RemoteMessage mensaje) async {
    final titulo = mensaje.notification?.title ?? 'Don Guerra';
    final cuerpo = mensaje.notification?.body ?? 'Tienes una nueva notificación.';
    await _locales.show(
      mensaje.hashCode,
      titulo,
      cuerpo,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _canal.id,
          _canal.name,
          channelDescription: _canal.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
      ),
      payload: jsonEncode(mensaje.data),
    );
  }
}

@pragma('vm:entry-point')
Future<void> manejarMensajeEnSegundoPlano(RemoteMessage mensaje) async {
  // Android muestra automáticamente los mensajes FCM que incluyen notification.
  debugPrint('Notificación recibida en segundo plano: ${mensaje.messageId}');
}
