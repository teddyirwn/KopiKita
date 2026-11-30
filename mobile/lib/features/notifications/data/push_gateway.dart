import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/push_notification_payload.dart';

/// Top-level background FCM handler required by `firebase_messaging`.
/// Keeps the background isolate alive safely without touching UI state.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (error) {
    if (kDebugMode) {
      debugPrint(
        '[KopiKita Push] Background Firebase initialization skipped: $error',
      );
    }
  }
}

/// Platform-agnostic push notification gateway enabling deterministic testing
/// via `FakePushGateway` while isolating Firebase & local notification plugins.
abstract class PushGateway {
  String? get platform; // 'android', 'ios', atau null
  bool get isSupported;

  Future<bool> initialize();
  Future<bool> hasPermission();
  Future<bool> requestPermission();
  Future<String?> getToken();
  Future<PushNotificationPayload?> getInitialNotification();
  Future<void> showHeadsUpNotification(PushNotificationPayload payload);

  Stream<String> get onTokenRefresh;
  Stream<PushNotificationPayload> get onForegroundMessage;
  Stream<PushNotificationPayload> get onNotificationTap;

  Future<void> dispose();
}

/// Production [PushGateway] backed by `firebase_core`, `firebase_messaging`,
/// and `flutter_local_notifications`.
class FirebasePushGateway implements PushGateway {
  FirebasePushGateway({
    FlutterLocalNotificationsPlugin? localNotificationsPlugin,
  }) : _localNotifications =
            localNotificationsPlugin ?? FlutterLocalNotificationsPlugin();

  static const String orderChannelId = 'kopikita_orders';
  static const String orderChannelName = 'Status Pesanan';
  static const String orderChannelDescription =
      'Notifikasi saat pesanan siap diambil atau dibatalkan oleh barista';

  static const AndroidNotificationChannel _orderAndroidChannel =
      AndroidNotificationChannel(
    orderChannelId,
    orderChannelName,
    description: orderChannelDescription,
    importance: Importance.max,
  );

  final FlutterLocalNotificationsPlugin _localNotifications;
  final StreamController<String> _tokenRefreshController =
      StreamController<String>.broadcast();
  final StreamController<PushNotificationPayload> _foregroundMessageController =
      StreamController<PushNotificationPayload>.broadcast();
  final StreamController<PushNotificationPayload> _notificationTapController =
      StreamController<PushNotificationPayload>.broadcast();

  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundMessageSub;
  StreamSubscription<RemoteMessage>? _openedAppSub;
  FirebaseMessaging? _messaging;
  bool _isInitialized = false;
  bool _isDisposed = false;

  static int notificationIdFor(PushNotificationPayload payload) {
    if (payload.hasValidOrderId) {
      return payload.orderId!;
    }
    return Object.hash(
          payload.type,
          payload.pickupCode,
          payload.title,
          payload.body,
        ) &
        0x7fffffff;
  }

  @override
  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  String? get platform {
    if (!isSupported) {
      return null;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'android';
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return 'ios';
    }
    return null;
  }

  @override
  Stream<String> get onTokenRefresh => _tokenRefreshController.stream;

  @override
  Stream<PushNotificationPayload> get onForegroundMessage =>
      _foregroundMessageController.stream;

  @override
  Stream<PushNotificationPayload> get onNotificationTap =>
      _notificationTapController.stream;

  @override
  Future<bool> initialize() async {
    if (_isDisposed) {
      return false;
    }
    if (_isInitialized) {
      return true;
    }
    if (!isSupported) {
      return false;
    }

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      final messaging = FirebaseMessaging.instance;

      const initSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      );

      await _localNotifications.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: _handleLocalNotificationResponse,
      );

      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _localNotifications
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        await androidPlugin?.createNotificationChannel(_orderAndroidChannel);
      }

      if (_isDisposed) {
        return false;
      }

      _messaging = messaging;
      // Backend API-12 (`FcmClient::sendToToken`) targets FCM HTTP v1 `message.token`
      // registration tokens rather than Firebase Installation IDs (`onRegistered`).
      // ignore: deprecated_member_use
      _tokenRefreshSub = messaging.onTokenRefresh.listen((refreshedToken) {
        if (!_isDisposed && !_tokenRefreshController.isClosed) {
          _tokenRefreshController.add(refreshedToken);
        }
      });
      _foregroundMessageSub = FirebaseMessaging.onMessage.listen((message) {
        if (!_isDisposed && !_foregroundMessageController.isClosed) {
          _foregroundMessageController.add(_payloadFromRemoteMessage(message));
        }
      });
      _openedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
        if (!_isDisposed && !_notificationTapController.isClosed) {
          _notificationTapController.add(_payloadFromRemoteMessage(message));
        }
      });

      _isInitialized = true;
      return true;
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[KopiKita Push] Push notifications disabled (init failed): $error',
        );
      }
      return false;
    }
  }

  @override
  Future<bool> hasPermission() async {
    if (!_isInitialized || _isDisposed || !isSupported) {
      return false;
    }
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _localNotifications
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        final enabled = await androidPlugin?.areNotificationsEnabled();
        if (enabled != null) {
          return enabled;
        }
      }
      final settings = await _messaging?.getNotificationSettings();
      return _isAuthorized(settings?.authorizationStatus);
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[KopiKita Push] Failed to check permission: $error');
      }
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    if (!_isInitialized || _isDisposed || !isSupported) {
      return false;
    }
    try {
      final settings = await _messaging?.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (_isAuthorized(settings?.authorizationStatus)) {
        return true;
      }
      return await hasPermission();
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[KopiKita Push] Failed to request permission: $error');
      }
      return false;
    }
  }

  @override
  Future<String?> getToken() async {
    if (!_isInitialized || _isDisposed || !isSupported) {
      return null;
    }
    try {
      // Backend API-12 (`FcmClient::sendToToken`) expects FCM registration tokens.
      // ignore: deprecated_member_use
      final token = await _messaging?.getToken();
      final trimmed = token?.trim();
      return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[KopiKita Push] Failed to fetch FCM token: $error');
      }
      return null;
    }
  }

  @override
  Future<PushNotificationPayload?> getInitialNotification() async {
    if (!_isInitialized || _isDisposed || !isSupported) {
      return null;
    }
    try {
      final initialMessage = await _messaging?.getInitialMessage();
      if (initialMessage != null) {
        return _payloadFromRemoteMessage(initialMessage);
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[KopiKita Push] Failed to read initial FCM message: $error');
      }
    }

    try {
      final launchDetails =
          await _localNotifications.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp == true) {
        return PushNotificationPayload.fromLocalPayloadJson(
          launchDetails?.notificationResponse?.payload,
        );
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[KopiKita Push] Failed to read local launch notification: $error',
        );
      }
    }

    return null;
  }

  @override
  Future<void> showHeadsUpNotification(PushNotificationPayload payload) async {
    if (!_isInitialized || _isDisposed || !isSupported) {
      return;
    }
    try {
      final androidDetails = AndroidNotificationDetails(
        orderChannelId,
        orderChannelName,
        channelDescription: orderChannelDescription,
        importance: Importance.max,
        priority: Priority.high,
        styleInformation: BigTextStyleInformation(payload.body),
      );
      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );
      final details = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
      );

      await _localNotifications.show(
        id: notificationIdFor(payload),
        title: payload.title,
        body: payload.body,
        notificationDetails: details,
        payload: payload.toLocalPayloadJson(),
      );
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[KopiKita Push] Failed to display local heads-up notification: $error',
        );
      }
    }
  }

  void _handleLocalNotificationResponse(NotificationResponse response) {
    if (_isDisposed || _notificationTapController.isClosed) {
      return;
    }
    final payload = PushNotificationPayload.fromLocalPayloadJson(
      response.payload,
    );
    if (payload != null) {
      _notificationTapController.add(payload);
    }
  }

  static PushNotificationPayload _payloadFromRemoteMessage(
    RemoteMessage message,
  ) {
    return PushNotificationPayload.fromRemoteData(
      data: message.data,
      notificationTitle: message.notification?.title,
      notificationBody: message.notification?.body,
    );
  }

  static bool _isAuthorized(AuthorizationStatus? status) {
    return status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;
  }

  @override
  Future<void> dispose() async {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    await _tokenRefreshSub?.cancel();
    await _foregroundMessageSub?.cancel();
    await _openedAppSub?.cancel();
    await _tokenRefreshController.close();
    await _foregroundMessageController.close();
    await _notificationTapController.close();
  }
}
