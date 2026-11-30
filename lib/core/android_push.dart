import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:ronditrack_mobile/core/push.dart';

class AndroidPush implements PushPlatform {
  new _(this._messaging, this._notifications);

  static const _channel = 'stokvel_updates';
  final FirebaseMessaging _messaging;
  final FlutterLocalNotificationsPlugin _notifications;
  final _localTaps = StreamController<Map<String, Object?>>.broadcast();
  int _notificationId = 0;

  static Future<PushPlatform?> configure() async {
    const values = [
      String.fromEnvironment('FIREBASE_API_KEY'),
      String.fromEnvironment('FIREBASE_APP_ID'),
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID'),
      String.fromEnvironment('FIREBASE_PROJECT_ID'),
    ];
    if (values.every((value) => value.trim().isEmpty)) return null;
    if (values.any((value) => value.trim().isEmpty)) {
      throw StateError('Supply all four Firebase configuration values.');
    }
    return await bestEffortPush(() async {
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: values[0],
          appId: values[1],
          messagingSenderId: values[2],
          projectId: values[3],
        ),
      );
      final notifications = FlutterLocalNotificationsPlugin();
      final push = AndroidPush._(FirebaseMessaging.instance, notifications);
      await notifications.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
        ),
        onDidReceiveNotificationResponse: (response) {
          final data = _localData(response.payload);
          if (data != null) push._localTaps.add(data);
        },
      );
      await notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              _channel,
              'Stokvel updates',
              importance: Importance.high,
            ),
          );
      return push;
    });
  }

  static Map<String, Object?>? _localData(String? route) {
    final parts = route?.split('/');
    if (parts == null || parts.length != 5) return null;
    return {'type': 'cycle_update', 'stokvelId': parts[2], 'cycleId': parts[4]};
  }

  @override
  Stream<String> get installations => _messaging.onRegistered;
  @override
  Stream<Map<String, Object?>> get foreground =>
      FirebaseMessaging.onMessage.map((message) => message.data);
  @override
  Stream<Map<String, Object?>> get taps =>
      Stream<Map<String, Object?>>.multi((controller) {
        final remote = FirebaseMessaging.onMessageOpenedApp.listen(
          (message) => controller.add(message.data),
        );
        final local = _localTaps.stream.listen(controller.add);
        controller.onCancel = () async {
          await remote.cancel();
          await local.cancel();
        };
      });

  @override
  Future<Map<String, Object?>?> initialTap() async {
    final remote = await _messaging.getInitialMessage();
    if (remote != null) return remote.data;
    final launch = await _notifications.getNotificationAppLaunchDetails();
    return launch?.didNotificationLaunchApp ?? false
        ? _localData(launch?.notificationResponse?.payload)
        : null;
  }

  @override
  Future<void> register() => _messaging.register();
  @override
  Future<void> unregister() => _messaging.unregister();
  @override
  Future<void> requestPermission() async {
    await _messaging.requestPermission();
  }

  @override
  Future<void> clear() => _notifications.cancelAll();

  @override
  Future<void> show(String route) => _notifications.show(
    id: _notificationId++,
    title: 'RondiTrack',
    body: 'There’s an update on your stokvel.',
    notificationDetails: const NotificationDetails(
      android: AndroidNotificationDetails(
        _channel,
        'Stokvel updates',
        visibility: NotificationVisibility.private,
        importance: Importance.high,
      ),
    ),
    payload: route,
  );
}
