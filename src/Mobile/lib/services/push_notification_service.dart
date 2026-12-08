import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../core/constants/api_constants.dart';

const String kOakwoodNotificationChannelId = 'oakwood_gate_alerts';
const String kOakwoodNotificationChannelName = 'Oakwood Gate & Visitor Alerts';
const String kOakwoodNotificationChannelDesc =
    'Instant alerts for gate entry/exit, visitors, and vehicle approvals.';

/// Top-level background handler required by Firebase Messaging when the app is
/// in the background or completely terminated.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}
}

class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  StreamSubscription<String>? _tokenRefreshSub;
  Dio? _boundDio;

  bool get isReady => _initialized;

  /// Call once in main() before runApp(). Safely no-ops if google-services.json
  /// has not been added to android/app/ yet.
  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;

    try {
      await Firebase.initializeApp();
    } catch (e) {
      debugPrint('[PushNotificationService] Firebase not configured yet: $e');
      return;
    }

    try {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      // Set up local notifications for foreground display + Android channel
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidInit);
      await _localNotifications.initialize(initSettings);

      const channel = AndroidNotificationChannel(
        kOakwoodNotificationChannelId,
        kOakwoodNotificationChannelName,
        description: kOakwoodNotificationChannelDesc,
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      );

      final androidPlugin =
          _localNotifications.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(channel);
      await androidPlugin?.requestNotificationsPermission();

      // Request Firebase notification permission (Android 13+ / iOS)
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      // Show heads-up notification when a push arrives while the app is open
      FirebaseMessaging.onMessage.listen(_showForegroundNotification);

      // Keep server token updated whenever FCM rotates the device token
      _tokenRefreshSub?.cancel();
      _tokenRefreshSub = messaging.onTokenRefresh.listen((newToken) {
        if (_boundDio != null && newToken.isNotEmpty) {
          _postToken(_boundDio!, newToken);
        }
      });

      _initialized = true;
      debugPrint('[PushNotificationService] Initialized successfully.');
    } catch (e) {
      debugPrint('[PushNotificationService] Setup error: $e');
    }
  }

  /// Registers this device's FCM token with Laravel for the currently logged-in user.
  Future<void> syncTokenWithServer(Dio dio) async {
    _boundDio = dio;
    if (!_initialized) return;

    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await _postToken(dio, token);
      }
    } catch (e) {
      debugPrint('[PushNotificationService] Failed to sync token: $e');
    }
  }

  /// Removes this device's FCM token from Laravel on logout.
  Future<void> unregisterTokenFromServer(Dio dio) async {
    if (!_initialized) return;

    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await dio.delete(
          ApiConstants.deviceToken,
          data: {'fcm_token': token},
        );
      }
    } catch (e) {
      debugPrint('[PushNotificationService] Failed to unregister token: $e');
    }
  }

  Future<void> _postToken(Dio dio, String token) async {
    try {
      await dio.post(
        ApiConstants.deviceToken,
        data: {
          'fcm_token': token,
          'platform': Platform.isIOS ? 'ios' : 'android',
        },
      );
    } catch (e) {
      debugPrint('[PushNotificationService] Token upload failed: $e');
    }
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;
    final title = notification?.title ??
        (message.data['title'] as String?) ??
        'Oakwood Subdivision';
    final body = notification?.body ?? (message.data['body'] as String?) ?? '';

    if (title.isEmpty && body.isEmpty) return;

    const androidDetails = AndroidNotificationDetails(
      kOakwoodNotificationChannelId,
      kOakwoodNotificationChannelName,
      channelDescription: kOakwoodNotificationChannelDesc,
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      icon: '@mipmap/ic_launcher',
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      const NotificationDetails(android: androidDetails),
    );
  }
}
