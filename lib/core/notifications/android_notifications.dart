import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AndroidNotifications {
  static const criticalChannel = 'aquaverse_critical_v1';
  static const routineChannel = 'aquaverse_updates_v1';
  final local = FlutterLocalNotificationsPlugin();
  bool ready = false;
  StreamSubscription<RemoteMessage>? _messages;
  StreamSubscription<RemoteMessage>? _opened;
  StreamSubscription<String>? _tokens;
  String? _account;
  Future<void> _serial = Future.value();

  Future<void> initialize(void Function() openAlerts) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    await local.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
      ),
      onDidReceiveNotificationResponse: (_) => openAlerts(),
    );
    final android = local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        criticalChannel,
        'Critical pond alerts',
        description: 'Time-sensitive pond risk warnings',
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
      ),
    );
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        routineChannel,
        'Farm updates',
        importance: Importance.defaultImportance,
      ),
    );
    try {
      await Firebase.initializeApp();
      ready = true;
    } catch (_) {
      // No Firebase configuration: local channels still exist, remote push unavailable.
      return;
    }
    _messages = FirebaseMessaging.onMessage.listen((message) async {
      if (_account == null || message.data['kind'] != 'alert') return;
      final urgent =
          message.data['severity'] == 'critical' ||
          message.data['severity'] == 'high';
      await local.show(
        (message.data['event_id'] ?? message.messageId ?? 'alert').hashCode &
            0x7fffffff,
        'AquaVerse',
        'A pond alert is available. Open the app to review.',
        NotificationDetails(
          android: AndroidNotificationDetails(
            urgent ? criticalChannel : routineChannel,
            urgent ? 'Critical pond alerts' : 'Farm updates',
            importance: urgent ? Importance.high : Importance.defaultImportance,
            priority: urgent ? Priority.high : Priority.defaultPriority,
            visibility: NotificationVisibility.private,
            icon: 'ic_notification',
          ),
        ),
      );
    });
    _opened = FirebaseMessaging.onMessageOpenedApp.listen((message) {
      if (message.data['kind'] == 'alert') openAlerts();
    });
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial?.data['kind'] == 'alert') openAlerts();
    final launch = await local.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) openAlerts();
  }

  // Called when an authenticated session becomes active. Serialized so an
  // account switch cannot race registration from the previous session.
  Future<void> activate(String? account, Dio? api, {bool prompt = false}) {
    _serial = _serial.catchError((Object _) {}).then((_) async {
      if (!ready) return;
      await _tokens?.cancel();
      _tokens = null;
      _account = account;
      if (account == null || api == null) {
        await FirebaseMessaging.instance.setAutoInitEnabled(false);
        await FirebaseMessaging.instance.deleteToken();
        await local.cancelAll();
        return;
      }
      final messaging = FirebaseMessaging.instance;
      final permission = prompt
          ? await messaging.requestPermission()
          : await messaging.getNotificationSettings();
      if (permission.authorizationStatus != AuthorizationStatus.authorized) {
        await messaging.setAutoInitEnabled(false);
        await messaging.deleteToken();
        return;
      }
      await messaging.setAutoInitEnabled(true);
      Future<void> register(String token) async {
        if (_account != account) return;
        await api.put('/v1/notifications/devices', data: {'token': token});
      }

      final token = await messaging.getToken();
      if (token != null) await register(token);
      _tokens = messaging.onTokenRefresh.listen((value) {
        register(value).catchError((Object _) {});
      });
    });
    return _serial;
  }

  Future<void> revoke(Dio api) async {
    if (!ready) return;
    final token = await FirebaseMessaging.instance.getToken();
    if (token != null) {
      try {
        await api.delete('/v1/notifications/devices', data: {'token': token});
      } catch (_) {}
    }
    await activate(null, null);
  }

  Future<void> dispose() async {
    await _messages?.cancel();
    await _opened?.cancel();
    await _tokens?.cancel();
  }
}

final androidNotificationsProvider = Provider<AndroidNotifications>((ref) {
  final service = AndroidNotifications();
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});
