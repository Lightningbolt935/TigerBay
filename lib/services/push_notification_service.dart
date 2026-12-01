import 'dart:async';
import 'dart:ui' show Color;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform, kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tigerbay_app/core/constants/app_routes.dart';

/// Top-level background handler required by `firebase_messaging`.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    debugPrint('[TigerBay Push] Background message received: ${message.messageId}');
  } catch (e) {
    debugPrint('[TigerBay Push] Background handler error: $e');
  }
}

/// Manages Firebase Cloud Messaging (FCM) permissions, device token registration
/// in Supabase (`user_push_tokens`), foreground banners, and tap routing.
class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  static const String _androidChannelId = 'tigerbay_alerts';
  static const String _androidChannelName = 'TigerBay Alerts & Offers';
  static const String _androidChannelDescription =
      'Exclusive lounge offers, reservation updates, and VIP announcements.';

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _permissionRequested = false;
  String? _cachedToken;
  void Function(String route)? _onRouteTap;

  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedAppSub;

  /// Registers a navigation callback (typically GoRouter) for notification taps.
  void setNavigationHandler(void Function(String route) handler) {
    _onRouteTap = handler;
  }

  /// Initializes local notification channels and FCM listeners.
  /// Safe to call multiple times; never throws into app startup.
  Future<void> initialize() async {
    if (_initialized || kIsWeb || Firebase.apps.isEmpty) return;

    try {
      const androidSettings =
          AndroidInitializationSettings('@drawable/ic_stat_tigerbay');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );

      await _localNotifications.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          _handlePayloadRoute(response.payload);
        },
      );

      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin =
            _localNotifications.resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        await androidPlugin?.createNotificationChannel(
          const AndroidNotificationChannel(
            _androidChannelId,
            _androidChannelName,
            description: _androidChannelDescription,
            importance: Importance.high,
          ),
        );
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        await FirebaseMessaging.instance
            .setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
      }

      _foregroundSub = FirebaseMessaging.onMessage.listen(_onForegroundMessage);
      _openedAppSub =
          FirebaseMessaging.onMessageOpenedApp.listen(_onMessageOpenedApp);
      _tokenRefreshSub =
          FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
        _cachedToken = newToken;
        unawaited(_upsertTokenToSupabase(newToken));
      });

      final initialMessage =
          await FirebaseMessaging.instance.getInitialMessage();
      if (initialMessage != null) {
        _onMessageOpenedApp(initialMessage);
      }

      _initialized = true;
      debugPrint('[TigerBay Push] Service initialized.');
    } catch (e) {
      debugPrint('[TigerBay Push] Initialization skipped/error: $e');
    }
  }

  /// Requests OS notification permission (once) and stores the device's FCM
  /// token for the currently signed-in Supabase user.
  Future<void> syncTokenForCurrentUser() async {
    if (kIsWeb || Firebase.apps.isEmpty) return;

    try {
      if (!_initialized) {
        await initialize();
      }

      final user = _currentSupabaseUser();
      if (user == null) return;

      if (!_permissionRequested) {
        _permissionRequested = true;
        final settings = await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        debugPrint(
          '[TigerBay Push] Permission status: ${settings.authorizationStatus}',
        );
      }

      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;

      _cachedToken = token;
      await _upsertTokenToSupabase(token);
    } catch (e) {
      debugPrint('[TigerBay Push] Token sync failed (non-fatal): $e');
    }
  }

  /// Removes this device's FCM token from `user_push_tokens` before sign-out
  /// so signed-out users stop receiving personal account notifications.
  Future<void> removeCurrentToken() async {
    if (kIsWeb || Firebase.apps.isEmpty) return;

    try {
      final user = _currentSupabaseUser();
      if (user == null) return;

      final token = _cachedToken ?? await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;

      await Supabase.instance.client
          .from('user_push_tokens')
          .delete()
          .eq('user_id', user.id)
          .eq('fcm_token', token);

      debugPrint('[TigerBay Push] Removed push token on sign-out.');
    } catch (e) {
      debugPrint('[TigerBay Push] Token removal failed (non-fatal): $e');
    }
  }

  Future<void> _upsertTokenToSupabase(String token) async {
    try {
      final user = _currentSupabaseUser();
      if (user == null) return;

      final platform =
          defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

      await Supabase.instance.client.from('user_push_tokens').upsert(
        {
          'user_id': user.id,
          'fcm_token': token,
          'device_os': platform,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
      );
      debugPrint('[TigerBay Push] Registered $platform FCM token.');
    } catch (e) {
      debugPrint('[TigerBay Push] Supabase token upsert failed: $e');
    }
  }

  void _onForegroundMessage(RemoteMessage message) {
    // iOS shows foreground banners natively via setForegroundNotificationPresentationOptions.
    if (defaultTargetPlatform != TargetPlatform.android) return;
    unawaited(showDataNotification(message));
  }

  /// Displays a styled Android notification with the full-color TigerBay logo.
  Future<void> showDataNotification(RemoteMessage message) async {
    final title =
        message.notification?.title ?? message.data['title']?.toString() ?? '';
    final body =
        message.notification?.body ?? message.data['body']?.toString() ?? '';
    if (title.isEmpty && body.isEmpty) return;

    if (!_initialized) {
      const androidSettings =
          AndroidInitializationSettings('@drawable/ic_stat_tigerbay');
      const initSettings = InitializationSettings(android: androidSettings);
      await _localNotifications.initialize(initSettings);
      final androidPlugin =
          _localNotifications.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _androidChannelId,
          _androidChannelName,
          description: _androidChannelDescription,
          importance: Importance.high,
        ),
      );
    }

    final route = _extractRoute(message.data);
    await _localNotifications.show(
      message.hashCode,
      title.isEmpty ? 'TigerBay' : title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannelId,
          _androidChannelName,
          channelDescription: _androidChannelDescription,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@drawable/ic_stat_tigerbay',
          largeIcon: DrawableResourceAndroidBitmap('ic_notification_large'),
          color: Color(0xFF111114),
        ),
      ),
      payload: route,
    );
  }

  void _onMessageOpenedApp(RemoteMessage message) {
    final route = _extractRoute(message.data);
    _handlePayloadRoute(route);
  }

  String _extractRoute(Map<String, dynamic> data) {
    final raw = data['route']?.toString().trim();
    if (raw != null && raw.startsWith('/')) {
      return raw;
    }
    return AppRoutes.notifications;
  }

  void _handlePayloadRoute(String? payload) {
    final target = (payload != null && payload.startsWith('/'))
        ? payload
        : AppRoutes.notifications;
    try {
      _onRouteTap?.call(target);
    } catch (e) {
      debugPrint('[TigerBay Push] Route tap failed: $e');
    }
  }

  User? _currentSupabaseUser() {
    try {
      return Supabase.instance.client.auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  void dispose() {
    _tokenRefreshSub?.cancel();
    _foregroundSub?.cancel();
    _openedAppSub?.cancel();
  }
}
