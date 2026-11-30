import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/device_token_repository.dart';
import '../data/push_gateway.dart';
import '../models/push_notification_payload.dart';

/// Coordinates OS notification permissions, FCM token registration/unregistration
/// (`POST`/`DELETE /api/v1/device-tokens`), foreground heads-up notifications +
/// instant `OrderController` refresh, and deep-link routing to `OrderTicketScreen`.
class PushNotificationController {
  PushNotificationController({
    required this._gateway,
    required this._repository,
    required this._isInitializingProvider,
    required this._isAuthenticatedProvider,
    required this._currentUserIdProvider,
    required this._tokenProvider,
    required this._onRefreshActiveOrders,
    required this._onRefreshOrderDetail,
    this._onOpenOrderTicket,
  });

  final PushGateway _gateway;
  final DeviceTokenRepository _repository;
  final bool Function() _isInitializingProvider;
  final bool Function() _isAuthenticatedProvider;
  final int? Function() _currentUserIdProvider;
  final String? Function() _tokenProvider;
  final Future<void> Function() _onRefreshActiveOrders;
  final Future<void> Function(int orderId) _onRefreshOrderDetail;
  Future<void> Function(int orderId)? _onOpenOrderTicket;

  Future<bool>? _initializeFuture;
  bool _isGatewayReady = false;
  bool _hasPermission = false;
  bool _hasRequestedPermissionInSession = false;
  String? _currentDeviceToken;
  int? _lastSyncedUserId;
  String? _lastSyncedDeviceToken;
  int? _inFlightSyncUserId;
  String? _inFlightSyncDeviceToken;
  int? _pendingDeepLinkOrderId;
  bool _isDisposed = false;

  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<PushNotificationPayload>? _foregroundMessageSub;
  StreamSubscription<PushNotificationPayload>? _notificationTapSub;

  bool get isGatewayReady => _isGatewayReady;
  bool get hasPermission => _hasPermission;
  String? get currentDeviceToken => _currentDeviceToken;
  int? get pendingDeepLinkOrderId => _pendingDeepLinkOrderId;
  bool get hasSyncedCurrentUser {
    final userId = _currentUserIdProvider();
    return userId != null &&
        _lastSyncedUserId == userId &&
        isValidDeviceToken(_lastSyncedDeviceToken);
  }

  static bool isValidDeviceToken(String? raw) {
    final trimmed = raw?.trim() ?? '';
    return trimmed.length >= 10 && trimmed.length <= 255;
  }

  static bool isValidPlatform(String? raw) {
    final normalized = raw?.trim().toLowerCase() ?? '';
    return normalized == 'android' || normalized == 'ios';
  }

  void setOnOpenOrderTicket(Future<void> Function(int orderId)? handler) {
    _onOpenOrderTicket = handler;
  }

  Future<bool> initialize() {
    if (_isDisposed) {
      return Future<bool>.value(false);
    }
    return _initializeFuture ??= _doInitialize();
  }

  Future<bool> _doInitialize() async {
    final ready = await _gateway.initialize();
    if (_isDisposed) {
      return false;
    }
    _isGatewayReady = ready;
    if (!ready) {
      return false;
    }

    _tokenRefreshSub = _gateway.onTokenRefresh.listen((token) {
      unawaited(_handleTokenRefresh(token));
    });
    _foregroundMessageSub = _gateway.onForegroundMessage.listen(
      _handleForegroundMessage,
    );
    _notificationTapSub = _gateway.onNotificationTap.listen(
      _handleNotificationTap,
    );

    final initialNotification = await _gateway.getInitialNotification();
    if (!_isDisposed && initialNotification != null) {
      _handleNotificationTap(initialNotification);
    }

    return true;
  }

  /// Ensures OS notification permission (requesting only when allowed) and
  /// registers the FCM device token for the authenticated customer session.
  Future<void> syncForAuthenticatedSession({
    bool requestPermissionIfNeeded = true,
  }) async {
    if (_isDisposed ||
        _isInitializingProvider() ||
        !_isAuthenticatedProvider()) {
      return;
    }

    final ready = await initialize();
    if (!ready ||
        _isDisposed ||
        _isInitializingProvider() ||
        !_isAuthenticatedProvider()) {
      return;
    }

    final platform = _gateway.platform;
    if (!isValidPlatform(platform)) {
      return;
    }

    if (requestPermissionIfNeeded && !_hasRequestedPermissionInSession) {
      _hasRequestedPermissionInSession = true;
      _hasPermission = await _gateway.requestPermission();
    } else {
      _hasPermission = await _gateway.hasPermission();
    }

    if (!_hasPermission || _isDisposed || !_isAuthenticatedProvider()) {
      return;
    }

    final candidate = isValidDeviceToken(_currentDeviceToken)
        ? _currentDeviceToken!.trim()
        : (await _gateway.getToken())?.trim();
    if (!isValidDeviceToken(candidate)) {
      return;
    }

    _currentDeviceToken = candidate;
    await _registerDeviceToken(
      deviceToken: candidate!,
      platform: platform!,
    );
  }

  /// Silently checks if the user enabled OS notification permissions in system
  /// settings while backgrounded and syncs the device token if needed.
  Future<void> handleAppResumed() async {
    if (_isDisposed ||
        _isInitializingProvider() ||
        !_isAuthenticatedProvider() ||
        hasSyncedCurrentUser) {
      return;
    }
    await syncForAuthenticatedSession(requestPermissionIfNeeded: false);
  }

  /// Best-effort `DELETE /api/v1/device-tokens` executed before Sanctum logout.
  Future<void> unregisterCurrentTokenBestEffort(String activeAuthToken) async {
    if (_isDisposed) {
      return;
    }

    var deviceToken = _currentDeviceToken ?? _lastSyncedDeviceToken;
    if (!isValidDeviceToken(deviceToken) && _isGatewayReady) {
      try {
        deviceToken = await _gateway.getToken();
      } catch (_) {
        deviceToken = null;
      }
    }

    _resetSyncTracking();
    _pendingDeepLinkOrderId = null;

    if (activeAuthToken.trim().isEmpty || !isValidDeviceToken(deviceToken)) {
      return;
    }

    try {
      await _repository.unregisterDeviceToken(
        token: activeAuthToken,
        deviceToken: deviceToken!.trim(),
      );
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[KopiKita Push] Best-effort DELETE /device-tokens failed: $error',
        );
      }
    }
  }

  /// Resets session sync tracking and pending deep-links on `401 Unauthorized`
  /// without issuing `DELETE /api/v1/device-tokens`.
  void clearSessionState() {
    _resetSyncTracking();
    _pendingDeepLinkOrderId = null;
  }

  /// Flushes any queued terminated-app deep-link once auth initialization finishes.
  void flushPendingDeepLink() {
    if (_isDisposed || _isInitializingProvider()) {
      return;
    }
    final pendingOrderId = _pendingDeepLinkOrderId;
    if (pendingOrderId == null) {
      return;
    }
    if (!_isAuthenticatedProvider()) {
      _pendingDeepLinkOrderId = null;
      return;
    }
    final openHandler = _onOpenOrderTicket;
    if (openHandler == null) {
      return;
    }
    _pendingDeepLinkOrderId = null;
    unawaited(_dispatchDeepLink(openHandler, pendingOrderId));
  }

  Future<void> _handleTokenRefresh(String rawToken) async {
    if (_isDisposed) {
      return;
    }
    final trimmed = rawToken.trim();
    if (!isValidDeviceToken(trimmed)) {
      return;
    }

    _currentDeviceToken = trimmed;
    _lastSyncedDeviceToken = null;

    if (_isInitializingProvider() || !_isAuthenticatedProvider()) {
      return;
    }

    final platform = _gateway.platform;
    if (!isValidPlatform(platform)) {
      return;
    }

    _hasPermission = await _gateway.hasPermission();
    if (!_hasPermission || _isDisposed || !_isAuthenticatedProvider()) {
      return;
    }

    await _registerDeviceToken(deviceToken: trimmed, platform: platform!);
  }

  Future<void> _registerDeviceToken({
    required String deviceToken,
    required String platform,
  }) async {
    final userId = _currentUserIdProvider();
    final authToken = _tokenProvider();
    if (userId == null || authToken == null || authToken.isEmpty) {
      return;
    }

    if (_lastSyncedUserId == userId && _lastSyncedDeviceToken == deviceToken) {
      return;
    }
    if (_inFlightSyncUserId == userId &&
        _inFlightSyncDeviceToken == deviceToken) {
      return;
    }

    _inFlightSyncUserId = userId;
    _inFlightSyncDeviceToken = deviceToken;

    try {
      await _repository.registerDeviceToken(
        token: authToken,
        deviceToken: deviceToken,
        platform: platform,
      );
      if (!_isDisposed &&
          _isAuthenticatedProvider() &&
          _currentUserIdProvider() == userId) {
        _lastSyncedUserId = userId;
        _lastSyncedDeviceToken = deviceToken;
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[KopiKita Push] Best-effort POST /device-tokens failed: $error',
        );
      }
    } finally {
      if (_inFlightSyncUserId == userId &&
          _inFlightSyncDeviceToken == deviceToken) {
        _inFlightSyncUserId = null;
        _inFlightSyncDeviceToken = null;
      }
    }
  }

  void _handleForegroundMessage(PushNotificationPayload payload) {
    if (_isDisposed ||
        _isInitializingProvider() ||
        !_isAuthenticatedProvider()) {
      return;
    }
    unawaited(_safeShowHeadsUp(payload));
    unawaited(_safeRefreshActiveOrders());
    if (payload.hasValidOrderId) {
      unawaited(_safeRefreshOrderDetail(payload.orderId!));
    }
  }

  void _handleNotificationTap(PushNotificationPayload payload) {
    if (_isDisposed || !payload.hasValidOrderId) {
      return;
    }
    final orderId = payload.orderId!;
    final openHandler = _onOpenOrderTicket;

    if (_isInitializingProvider() || openHandler == null) {
      _pendingDeepLinkOrderId = orderId;
      return;
    }
    if (!_isAuthenticatedProvider()) {
      _pendingDeepLinkOrderId = null;
      return;
    }
    unawaited(_dispatchDeepLink(openHandler, orderId));
  }

  Future<void> _dispatchDeepLink(
    Future<void> Function(int orderId) handler,
    int orderId,
  ) async {
    try {
      await handler(orderId);
    } catch (error) {
      if (kDebugMode) {
        debugPrint('[KopiKita Push] Deep-link handler error: $error');
      }
    }
  }

  Future<void> _safeShowHeadsUp(PushNotificationPayload payload) async {
    try {
      await _gateway.showHeadsUpNotification(payload);
    } catch (_) {}
  }

  Future<void> _safeRefreshActiveOrders() async {
    try {
      await _onRefreshActiveOrders();
    } catch (_) {}
  }

  Future<void> _safeRefreshOrderDetail(int orderId) async {
    try {
      await _onRefreshOrderDetail(orderId);
    } catch (_) {}
  }

  void _resetSyncTracking() {
    _lastSyncedUserId = null;
    _lastSyncedDeviceToken = null;
    _inFlightSyncUserId = null;
    _inFlightSyncDeviceToken = null;
    _hasRequestedPermissionInSession = false;
  }

  Future<void> dispose() async {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    await _tokenRefreshSub?.cancel();
    await _foregroundMessageSub?.cancel();
    await _notificationTapSub?.cancel();
    await _gateway.dispose();
  }
}
