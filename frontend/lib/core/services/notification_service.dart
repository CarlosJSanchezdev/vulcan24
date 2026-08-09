import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  FirebaseMessaging? _firebaseMessaging;
  bool _isInitialized = false;

  Function(RemoteMessage)? onMessageReceived;

  Future<void> initialize({
    Function(RemoteMessage)? onMessageReceived,
  }) async {
    this.onMessageReceived = onMessageReceived;

    try {
      _firebaseMessaging = FirebaseMessaging.instance;
      
      NotificationSettings settings = await _firebaseMessaging!.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        debugPrint('FCM: User granted permission');
      } else if (settings.authorizationStatus == AuthorizationStatus.provisional) {
        debugPrint('FCM: User granted provisional permission');
      } else {
        debugPrint('FCM: User declined permission');
      }

      FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
      FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageOpenedApp);
      FirebaseMessaging.onBackgroundMessage(_handleBackgroundMessage);
      _isInitialized = true;
    } catch (e) {
      debugPrint('FCM initialization failed (non-blocking): $e');
    }
  }

  Future<String?> getToken() async {
    if (!_isInitialized || _firebaseMessaging == null) return null;
    try {
      return await _firebaseMessaging!.getToken();
    } catch (e) {
      debugPrint('FCM getToken failed: $e');
      return null;
    }
  }

  Stream<String?> get onTokenRefresh {
    if (!_isInitialized || _firebaseMessaging == null) {
      return const Stream.empty();
    }
    return _firebaseMessaging!.onTokenRefresh;
  }

  void _handleForegroundMessage(RemoteMessage message) {
    debugPrint('FCM Foreground message: ${message.messageId}');
    onMessageReceived?.call(message);
  }

  void _handleMessageOpenedApp(RemoteMessage message) {
    debugPrint('FCM App opened from notification: ${message.messageId}');
    onMessageReceived?.call(message);
  }

  @pragma('vm:entry-point')
  static Future<void> _handleBackgroundMessage(RemoteMessage message) async {
    debugPrint('FCM Background message: ${message.messageId}');
  }

  Map<String, dynamic> parseNotificationData(RemoteMessage message) {
    return {
      'id': message.messageId,
      'title': message.notification?.title,
      'body': message.notification?.body,
      'data': message.data,
      'timestamp': DateTime.now().toIso8601String(),
    };
  }
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await FirebaseMessaging.instance;
}
