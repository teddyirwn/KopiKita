import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:mobile/core/config/app_config.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/network/api_exception.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/core/theme/kopikita_theme.dart';
import 'package:mobile/features/auth/controllers/auth_controller.dart';
import 'package:mobile/features/notifications/controllers/push_notification_controller.dart';
import 'package:mobile/features/notifications/data/device_token_repository.dart';
import 'package:mobile/features/notifications/data/push_gateway.dart';
import 'package:mobile/features/notifications/models/device_token_model.dart';
import 'package:mobile/features/notifications/models/push_notification_payload.dart';
import 'package:mobile/features/orders/controllers/order_controller.dart';
import 'package:mobile/features/orders/data/order_repository.dart';
import 'package:mobile/features/orders/models/order_status.dart';
import 'package:mobile/features/orders/screens/order_ticket_screen.dart';
import 'package:mobile/main.dart';

class FakePushGateway implements PushGateway {
  FakePushGateway({
    this.supported = true,
    this.platformValue = 'android',
    this.initializeResult = true,
    this.permissionGranted = true,
    this.permissionInitiallyGranted,
    this.token = 'fcm_fake_device_token_1234567890',
    this.initialNotification,
  });

  final bool supported;
  final String? platformValue;
  final bool initializeResult;
  bool permissionGranted;
  bool? permissionInitiallyGranted;
  String? token;
  PushNotificationPayload? initialNotification;

  int initializeCalls = 0;
  int hasPermissionCalls = 0;
  int requestPermissionCalls = 0;
  int getTokenCalls = 0;
  final List<PushNotificationPayload> shownHeadsUpNotifications =
      <PushNotificationPayload>[];

  final StreamController<String> _tokenRefreshController =
      StreamController<String>.broadcast();
  final StreamController<PushNotificationPayload> _foregroundMessageController =
      StreamController<PushNotificationPayload>.broadcast();
  final StreamController<PushNotificationPayload> _notificationTapController =
      StreamController<PushNotificationPayload>.broadcast();

  @override
  bool get isSupported => supported;

  @override
  String? get platform => supported ? platformValue : null;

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
    initializeCalls++;
    return supported && initializeResult;
  }

  @override
  Future<bool> hasPermission() async {
    hasPermissionCalls++;
    return permissionInitiallyGranted ?? permissionGranted;
  }

  @override
  Future<bool> requestPermission() async {
    requestPermissionCalls++;
    permissionInitiallyGranted = permissionGranted;
    return permissionGranted;
  }

  @override
  Future<String?> getToken() async {
    getTokenCalls++;
    return token;
  }

  @override
  Future<PushNotificationPayload?> getInitialNotification() async {
    final pending = initialNotification;
    initialNotification = null;
    return pending;
  }

  @override
  Future<void> showHeadsUpNotification(PushNotificationPayload payload) async {
    shownHeadsUpNotifications.add(payload);
  }

  void emitTokenRefresh(String newToken) {
    token = newToken;
    _tokenRefreshController.add(newToken);
  }

  void emitForegroundMessage(PushNotificationPayload payload) {
    _foregroundMessageController.add(payload);
  }

  void emitNotificationTap(PushNotificationPayload payload) {
    _notificationTapController.add(payload);
  }

  @override
  Future<void> dispose() async {
    await _tokenRefreshController.close();
    await _foregroundMessageController.close();
    await _notificationTapController.close();
  }
}

void main() {
  setUpAll(() {
    KopiKitaTypography.useRuntimeGoogleFonts = false;
  });

  group('MOB-07 ApiClient & DeviceTokenRepository contract', () {
    test(
      'POST /device-tokens sends Bearer header, trimmed payload, and parses DeviceTokenModel',
      () async {
        late http.Request captured;
        final mockHttp = MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Device token berhasil didaftarkan',
              'meta': <String, dynamic>{
                'server_time': '2026-11-30T09:15:00+07:00',
              },
              'data': <String, dynamic>{
                'id': 42,
                'platform': 'android',
                'last_used_at': '2026-11-30T09:15:00+07:00',
              },
            }),
            200,
          );
        });

        final client = ApiClient(
          config: AppConfig(apiBaseUrl: 'http://localhost:8000/api/v1'),
          httpClient: mockHttp,
        );
        final repository = DeviceTokenRepository(apiClient: client);

        final response = await repository.registerDeviceToken(
          token: 'sanctum_customer_token',
          deviceToken: '  fcm_token_android_1234567890  ',
          platform: ' ANDROID ',
        );

        expect(captured.method, 'POST');
        expect(
          captured.url.toString(),
          'http://localhost:8000/api/v1/device-tokens',
        );
        expect(
          captured.headers['Authorization'],
          'Bearer sanctum_customer_token',
        );
        expect(jsonDecode(captured.body), <String, dynamic>{
          'token': 'fcm_token_android_1234567890',
          'platform': 'android',
        });
        expect(
          response.data,
          const DeviceTokenModel(
            id: 42,
            platform: 'android',
            lastUsedAt: '2026-11-30T09:15:00+07:00',
          ),
        );
      },
    );

    test(
      'DELETE /device-tokens sends Bearer header and JSON body with token',
      () async {
        late http.Request captured;
        final mockHttp = MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Device token berhasil dihapus',
              'meta': <String, dynamic>{
                'server_time': '2026-11-30T09:20:00+07:00',
              },
              'data': null,
            }),
            200,
          );
        });

        final client = ApiClient(
          config: AppConfig(apiBaseUrl: 'http://localhost:8000/api/v1'),
          httpClient: mockHttp,
        );
        final repository = DeviceTokenRepository(apiClient: client);

        final response = await repository.unregisterDeviceToken(
          token: 'sanctum_customer_token',
          deviceToken: '  fcm_token_android_1234567890  ',
        );

        expect(captured.method, 'DELETE');
        expect(
          captured.url.toString(),
          'http://localhost:8000/api/v1/device-tokens',
        );
        expect(
          captured.headers['Authorization'],
          'Bearer sanctum_customer_token',
        );
        expect(jsonDecode(captured.body), <String, dynamic>{
          'token': 'fcm_token_android_1234567890',
        });
        expect(response.success, isTrue);
      },
    );

    test(
      'in-app mock supports upsert, cross-account reassign, idempotent delete, validation, and BR-09 reset cleanup',
      () async {
        final client = ApiClient(config: AppConfig(useMockApi: true));
        final customer1 = await client.login(
          email: 'customer1@kopikita.test',
          password: 'password',
        );
        final customer2 = await client.register(
          name: 'Siti Rahma',
          email: 'siti.rahma@kopikita.test',
          phoneNumber: '081355566677',
          password: 'Password123!',
        );

        // Validation error for short token & invalid platform.
        await expectLater(
          client.registerDeviceToken(
            token: customer1.data.token,
            deviceToken: 'short',
            platform: 'android',
          ),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 422)
                .having((e) => e.code, 'code', 'VALIDATION_ERROR'),
          ),
        );
        await expectLater(
          client.registerDeviceToken(
            token: customer1.data.token,
            deviceToken: 'fcm_valid_device_token_0001',
            platform: 'web',
          ),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 422)
                .having((e) => e.code, 'code', 'VALIDATION_ERROR'),
          ),
        );

        // Upsert on customer 1.
        final first = await client.registerDeviceToken(
          token: customer1.data.token,
          deviceToken: 'fcm_valid_device_token_0001',
          platform: 'android',
        );
        expect(first.data.platform, 'android');
        expect(
          client.debugMockDeviceTokenOwners['fcm_valid_device_token_0001'],
          customer1.data.user.id,
        );

        // Same token registered by customer 2 reassigns ownership without creating duplicate ID.
        final reassigned = await client.registerDeviceToken(
          token: customer2.data.token,
          deviceToken: 'fcm_valid_device_token_0001',
          platform: 'android',
        );
        expect(reassigned.data.id, first.data.id);
        expect(
          client.debugMockDeviceTokenOwners['fcm_valid_device_token_0001'],
          customer2.data.user.id,
        );

        // Customer 1 cannot delete customer 2's token, yet delete remains idempotent 200 OK.
        final deleteOther = await client.unregisterDeviceToken(
          token: customer1.data.token,
          deviceToken: 'fcm_valid_device_token_0001',
        );
        expect(deleteOther.success, isTrue);
        expect(
          client.debugMockDeviceTokenOwners['fcm_valid_device_token_0001'],
          customer2.data.user.id,
        );

        // Customer 2 deletes own token; repeating delete stays idempotent.
        await client.unregisterDeviceToken(
          token: customer2.data.token,
          deviceToken: 'fcm_valid_device_token_0001',
        );
        expect(
          client.debugMockDeviceTokenOwners
              .containsKey('fcm_valid_device_token_0001'),
          isFalse,
        );
        final deleteAgain = await client.unregisterDeviceToken(
          token: customer2.data.token,
          deviceToken: 'fcm_valid_device_token_0001',
        );
        expect(deleteAgain.success, isTrue);

        // BR-09: reset-password removes all device tokens owned by that user.
        await client.registerDeviceToken(
          token: customer1.data.token,
          deviceToken: 'fcm_customer1_before_reset',
          platform: 'android',
        );
        await client.forgotPassword(email: 'customer1@kopikita.test');
        final otp = client.debugMockOtpFor('customer1@kopikita.test')!;
        await client.resetPassword(
          email: 'customer1@kopikita.test',
          otp: otp,
          password: 'NewPassword123!',
          passwordConfirmation: 'NewPassword123!',
        );
        expect(
          client.debugMockDeviceTokenOwners
              .containsKey('fcm_customer1_before_reset'),
          isFalse,
        );
      },
    );
  });

  group('MOB-07 PushNotificationPayload parsing & serialization', () {
    test(
      'parses ORDER_READY SendOrderStatusPush payload with string order_id',
      () {
        final payload = PushNotificationPayload.fromRemoteData(
          notificationTitle: 'Pesanan K7P9M2 Siap Diambil!',
          notificationBody:
              'KopiKita Sudirman Plaza · 2× Es Kopi Susu Gula Aren · Total Rp 44.000 (bayar di kasir)',
          data: const <String, dynamic>{
            'type': 'ORDER_READY',
            'order_id': '104',
            'pickup_code': 'K7P9M2',
            'status': 'SIAP_DIAMBIL',
            'outlet_name': 'KopiKita Sudirman Plaza',
          },
        );

        expect(payload.type, 'ORDER_READY');
        expect(payload.orderId, 104);
        expect(payload.hasValidOrderId, isTrue);
        expect(payload.pickupCode, 'K7P9M2');
        expect(payload.status, 'SIAP_DIAMBIL');
        expect(payload.outletName, 'KopiKita Sudirman Plaza');
        expect(payload.title, 'Pesanan K7P9M2 Siap Diambil!');
        expect(payload.body, contains('bayar di kasir'));
      },
    );

    test(
      'parses ORDER_CANCELLED payload, builds fallback text when notification fields missing, and round-trips local JSON',
      () {
        final payload = PushNotificationPayload.fromRemoteData(
          data: const <String, dynamic>{
            'type': 'ORDER_CANCELLED',
            'order_id': 205,
            'pickup_code': 'M9X4Q1',
            'status': 'DIBATALKAN',
            'outlet_name': 'KopiKita Kuningan Tower',
            'cancel_reason': 'Stok susu oat habis',
          },
        );

        expect(payload.orderId, 205);
        expect(payload.title, 'Pesanan M9X4Q1 Dibatalkan');
        expect(payload.body, 'KopiKita Kuningan Tower: Stok susu oat habis');

        final encoded = payload.toLocalPayloadJson();
        final decoded = PushNotificationPayload.fromLocalPayloadJson(encoded);
        expect(decoded, payload);
      },
    );

    test(
      'treats non-positive or non-numeric order_id as null and ignores malformed local JSON',
      () {
        final invalidZero = PushNotificationPayload.fromRemoteData(
          data: const <String, dynamic>{
            'type': 'ORDER_READY',
            'order_id': '0',
            'pickup_code': 'A1B2C3',
          },
        );
        final invalidAlpha = PushNotificationPayload.fromRemoteData(
          data: const <String, dynamic>{
            'type': 'ORDER_READY',
            'order_id': 'abc',
          },
        );

        expect(invalidZero.orderId, isNull);
        expect(invalidZero.hasValidOrderId, isFalse);
        expect(invalidAlpha.orderId, isNull);
        expect(invalidAlpha.title, 'Pesanan Siap Diambil!');
        expect(
          PushNotificationPayload.fromLocalPayloadJson('not-json'),
          isNull,
        );
        expect(PushNotificationPayload.fromLocalPayloadJson(''), isNull);
        expect(PushNotificationPayload.fromLocalPayloadJson(null), isNull);
      },
    );
  });

  group('MOB-07 FirebasePushGateway safety & AuthController beforeLogout hook', () {
    test(
      'FirebasePushGateway degrades safely when Firebase is not configured in test environment',
      () async {
        final gateway = FirebasePushGateway();
        addTearDown(gateway.dispose);

        final initialized = await gateway.initialize();
        expect(initialized, isFalse);
        expect(await gateway.hasPermission(), isFalse);
        expect(await gateway.requestPermission(), isFalse);
        expect(await gateway.getToken(), isNull);
        expect(await gateway.getInitialNotification(), isNull);

        expect(
          FirebasePushGateway.notificationIdFor(
            PushNotificationPayload.fromRemoteData(
              data: const <String, dynamic>{
                'type': 'ORDER_READY',
                'order_id': '104',
              },
            ),
          ),
          104,
        );
      },
    );

    test(
      'FirebasePushGateway reports unsupported on desktop target platforms',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        try {
          final gateway = FirebasePushGateway();
          addTearDown(gateway.dispose);

          expect(gateway.isSupported, isFalse);
          expect(gateway.platform, isNull);
          expect(await gateway.initialize(), isFalse);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );

    test(
      'AuthController.logout runs beforeLogout strictly before POST /auth/logout and clearSession',
      () async {
        final events = <String>[];
        final mockHttp = MockClient((request) async {
          events.add('${request.method} ${request.url.path}');
          if (request.url.path.endsWith('/auth/login')) {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'message': 'Login berhasil',
                'meta': <String, dynamic>{
                  'server_time': '2026-11-30T09:00:00+07:00',
                },
                'data': <String, dynamic>{
                  'token': 'sanctum_token_order_check',
                  'user': <String, dynamic>{
                    'id': 1,
                    'name': 'Budi Santoso',
                    'email': 'customer1@kopikita.test',
                    'phone_number': '081234567890',
                    'role': 'customer',
                    'outlet_id': null,
                  },
                },
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Logout berhasil',
              'meta': <String, dynamic>{
                'server_time': '2026-11-30T09:05:00+07:00',
              },
              'data': null,
            }),
            200,
          );
        });

        final config = AppConfig(apiBaseUrl: 'http://localhost:8000/api/v1');
        final apiClient = ApiClient(config: config, httpClient: mockHttp);
        final tokenStorage = TokenStorage(useMemoryOnly: true);
        final authController = AuthController(
          config: config,
          apiClient: apiClient,
          tokenStorage: tokenStorage,
        );
        addTearDown(authController.dispose);

        authController.setBeforeLogoutHook((activeToken) async {
          events.add('beforeLogout:$activeToken');
          expect(await tokenStorage.readToken(), activeToken);
        });

        await authController.restoreSession();
        final loggedIn = await authController.login(
          email: 'customer1@kopikita.test',
          password: 'password',
        );
        expect(loggedIn, isTrue);

        await authController.logout();

        expect(events, <String>[
          'POST /api/v1/auth/login',
          'beforeLogout:sanctum_token_order_check',
          'POST /api/v1/auth/logout',
        ]);
        expect(authController.isAuthenticated, isFalse);
        expect(await tokenStorage.readToken(), isNull);
      },
    );

    test(
      'AuthController.logout still completes cleanly if beforeLogout throws',
      () async {
        final config = AppConfig(useMockApi: true);
        final apiClient = ApiClient(config: config);
        final tokenStorage = TokenStorage(useMemoryOnly: true);
        final authController = AuthController(
          config: config,
          apiClient: apiClient,
          tokenStorage: tokenStorage,
          beforeLogout: (_) async {
            throw Exception('simulated network failure');
          },
        );
        addTearDown(authController.dispose);

        await authController.restoreSession();
        expect(
          await authController.login(
            email: 'customer1@kopikita.test',
            password: 'password',
          ),
          isTrue,
        );

        await authController.logout();

        expect(authController.isAuthenticated, isFalse);
        expect(authController.token, isNull);
        expect(await tokenStorage.readToken(), isNull);
      },
    );
  });

  group('MOB-07 PushNotificationController unit tests', () {
    test(
      'syncs token after login without duplicate POST, and respects denied permission',
      () async {
        final postTokens = <String>[];
        final mockHttp = MockClient((request) async {
          if (request.method == 'POST' &&
              request.url.path.endsWith('/device-tokens')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            postTokens.add('${body['token']}@${body['platform']}');
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'message': 'Device token berhasil didaftarkan',
                'meta': <String, dynamic>{
                  'server_time': '2026-11-30T09:15:00+07:00',
                },
                'data': <String, dynamic>{
                  'id': 1,
                  'platform': body['platform'],
                  'last_used_at': '2026-11-30T09:15:00+07:00',
                },
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'OK',
              'meta': <String, dynamic>{
                'server_time': '2026-11-30T09:15:00+07:00',
              },
              'data': null,
            }),
            200,
          );
        });

        final apiClient = ApiClient(
          config: AppConfig(apiBaseUrl: 'http://localhost:8000/api/v1'),
          httpClient: mockHttp,
        );
        final gateway = FakePushGateway(
          permissionGranted: false,
          permissionInitiallyGranted: false,
          token: 'fcm_token_permission_test_001',
        );
        var isInitializing = false;
        var isAuthenticated = true;
        int? currentUserId = 1;
        String? authToken = 'sanctum_token_1';

        final controller = PushNotificationController(
          gateway: gateway,
          repository: DeviceTokenRepository(apiClient: apiClient),
          isInitializingProvider: () => isInitializing,
          isAuthenticatedProvider: () => isAuthenticated,
          currentUserIdProvider: () => currentUserId,
          tokenProvider: () => authToken,
          onRefreshActiveOrders: () async {},
          onRefreshOrderDetail: (_) async {},
        );
        addTearDown(controller.dispose);

        // Permission denied: no POST /device-tokens, no error.
        await controller.syncForAuthenticatedSession(
          requestPermissionIfNeeded: true,
        );
        expect(gateway.requestPermissionCalls, 1);
        expect(postTokens, isEmpty);

        // User enables notifications in OS Settings and returns to app (resumed):
        // uses silent hasPermission() without triggering another permission prompt.
        gateway.permissionGranted = true;
        gateway.permissionInitiallyGranted = true;
        await controller.handleAppResumed();
        expect(gateway.requestPermissionCalls, 1);
        expect(gateway.hasPermissionCalls, greaterThanOrEqualTo(1));
        expect(postTokens, <String>['fcm_token_permission_test_001@android']);

        // Re-syncing for the same (userId, token) must not send duplicate POST.
        await controller.syncForAuthenticatedSession(
          requestPermissionIfNeeded: true,
        );
        expect(postTokens, hasLength(1));
      },
    );

    test(
      'handles onTokenRefresh immediately when authenticated and defers when logged out',
      () async {
        final apiClient = ApiClient(config: AppConfig(useMockApi: true));
        final session = await apiClient.login(
          email: 'customer1@kopikita.test',
          password: 'password',
        );
        final gateway = FakePushGateway(
          token: 'fcm_initial_token_000001',
          permissionGranted: true,
          permissionInitiallyGranted: true,
        );

        var isAuthenticated = false;
        int? currentUserId;
        String? authToken;

        final controller = PushNotificationController(
          gateway: gateway,
          repository: DeviceTokenRepository(apiClient: apiClient),
          isInitializingProvider: () => false,
          isAuthenticatedProvider: () => isAuthenticated,
          currentUserIdProvider: () => currentUserId,
          tokenProvider: () => authToken,
          onRefreshActiveOrders: () async {},
          onRefreshOrderDetail: (_) async {},
        );
        addTearDown(controller.dispose);

        await controller.initialize();

        // Token refreshes while logged out -> stored locally only, not sent.
        gateway.emitTokenRefresh('fcm_refreshed_before_login_01');
        await Future<void>.delayed(Duration.zero);
        expect(apiClient.debugMockDeviceTokenOwners, isEmpty);
        expect(controller.currentDeviceToken, 'fcm_refreshed_before_login_01');

        // Login completes -> deferred token is registered.
        isAuthenticated = true;
        currentUserId = session.data.user.id;
        authToken = session.data.token;
        await controller.syncForAuthenticatedSession(
          requestPermissionIfNeeded: true,
        );
        expect(
          apiClient.debugMockDeviceTokenOwners['fcm_refreshed_before_login_01'],
          session.data.user.id,
        );

        // Token refreshes while authenticated with permission -> immediately registered.
        gateway.emitTokenRefresh('fcm_refreshed_while_logged_in');
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(
          apiClient.debugMockDeviceTokenOwners['fcm_refreshed_while_logged_in'],
          session.data.user.id,
        );
      },
    );

    test(
      'unregisterCurrentTokenBestEffort calls DELETE and clearSessionState skips DELETE on 401',
      () async {
        final apiCalls = <String>[];
        final mockHttp = MockClient((request) async {
          apiCalls.add('${request.method} ${request.url.path}');
          if (request.method == 'POST') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'message': 'Device token berhasil didaftarkan',
                'meta': <String, dynamic>{
                  'server_time': '2026-11-30T09:15:00+07:00',
                },
                'data': <String, dynamic>{
                  'id': 9,
                  'platform': 'android',
                  'last_used_at': '2026-11-30T09:15:00+07:00',
                },
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Device token berhasil dihapus',
              'meta': <String, dynamic>{
                'server_time': '2026-11-30T09:16:00+07:00',
              },
              'data': null,
            }),
            200,
          );
        });

        final apiClient = ApiClient(
          config: AppConfig(apiBaseUrl: 'http://localhost:8000/api/v1'),
          httpClient: mockHttp,
        );
        final gateway = FakePushGateway(token: 'fcm_logout_and_401_token');
        var isAuthenticated = true;
        int? currentUserId = 1;
        String? authToken = 'sanctum_tok_a';

        final controller = PushNotificationController(
          gateway: gateway,
          repository: DeviceTokenRepository(apiClient: apiClient),
          isInitializingProvider: () => false,
          isAuthenticatedProvider: () => isAuthenticated,
          currentUserIdProvider: () => currentUserId,
          tokenProvider: () => authToken,
          onRefreshActiveOrders: () async {},
          onRefreshOrderDetail: (_) async {},
        );
        addTearDown(controller.dispose);

        await controller.syncForAuthenticatedSession(
          requestPermissionIfNeeded: true,
        );
        expect(apiCalls, <String>['POST /api/v1/device-tokens']);

        // Normal logout calls DELETE /device-tokens.
        await controller.unregisterCurrentTokenBestEffort('sanctum_tok_a');
        expect(apiCalls, <String>[
          'POST /api/v1/device-tokens',
          'DELETE /api/v1/device-tokens',
        ]);

        // Login as second user triggers POST again.
        currentUserId = 2;
        authToken = 'sanctum_tok_b';
        await controller.syncForAuthenticatedSession(
          requestPermissionIfNeeded: true,
        );
        expect(apiCalls, <String>[
          'POST /api/v1/device-tokens',
          'DELETE /api/v1/device-tokens',
          'POST /api/v1/device-tokens',
        ]);

        // 401 session expiration resets state WITHOUT calling DELETE.
        isAuthenticated = false;
        currentUserId = null;
        authToken = null;
        controller.clearSessionState();
        expect(apiCalls, hasLength(3));
        expect(controller.hasSyncedCurrentUser, isFalse);
      },
    );

    test(
      'foreground message shows heads-up and refreshes orders only when authenticated',
      () async {
        final apiClient = ApiClient(config: AppConfig(useMockApi: true));
        final gateway = FakePushGateway();
        var isAuthenticated = false;
        var activeRefreshes = 0;
        final refreshedOrderIds = <int>[];

        final controller = PushNotificationController(
          gateway: gateway,
          repository: DeviceTokenRepository(apiClient: apiClient),
          isInitializingProvider: () => false,
          isAuthenticatedProvider: () => isAuthenticated,
          currentUserIdProvider: () => isAuthenticated ? 1 : null,
          tokenProvider: () => isAuthenticated ? 'tok' : null,
          onRefreshActiveOrders: () async {
            activeRefreshes++;
          },
          onRefreshOrderDetail: (orderId) async {
            refreshedOrderIds.add(orderId);
          },
        );
        addTearDown(controller.dispose);

        await controller.initialize();

        final readyPayload = PushNotificationPayload.fromRemoteData(
          notificationTitle: 'Pesanan K7P9M2 Siap Diambil!',
          notificationBody: 'KopiKita Sudirman Plaza · 1× Americano',
          data: const <String, dynamic>{
            'type': 'ORDER_READY',
            'order_id': '201',
            'pickup_code': 'K7P9M2',
            'status': 'SIAP_DIAMBIL',
          },
        );

        // Ignored while unauthenticated.
        gateway.emitForegroundMessage(readyPayload);
        await Future<void>.delayed(Duration.zero);
        expect(gateway.shownHeadsUpNotifications, isEmpty);
        expect(activeRefreshes, 0);
        expect(refreshedOrderIds, isEmpty);

        // Processed when authenticated.
        isAuthenticated = true;
        gateway.emitForegroundMessage(readyPayload);
        await Future<void>.delayed(Duration.zero);
        expect(gateway.shownHeadsUpNotifications, <PushNotificationPayload>[
          readyPayload,
        ]);
        expect(activeRefreshes, 1);
        expect(refreshedOrderIds, <int>[201]);
      },
    );

    test(
      'queues deep-link during initialization and clears it if session is unauthenticated',
      () async {
        final apiClient = ApiClient(config: AppConfig(useMockApi: true));
        final gateway = FakePushGateway(
          initialNotification: PushNotificationPayload.fromRemoteData(
            data: const <String, dynamic>{
              'type': 'ORDER_READY',
              'order_id': '305',
            },
          ),
        );
        var isInitializing = true;
        var isAuthenticated = false;
        final openedOrders = <int>[];

        final controller = PushNotificationController(
          gateway: gateway,
          repository: DeviceTokenRepository(apiClient: apiClient),
          isInitializingProvider: () => isInitializing,
          isAuthenticatedProvider: () => isAuthenticated,
          currentUserIdProvider: () => isAuthenticated ? 1 : null,
          tokenProvider: () => isAuthenticated ? 'tok' : null,
          onRefreshActiveOrders: () async {},
          onRefreshOrderDetail: (_) async {},
          onOpenOrderTicket: (orderId) async {
            openedOrders.add(orderId);
          },
        );
        addTearDown(controller.dispose);

        await controller.initialize();
        expect(controller.pendingDeepLinkOrderId, 305);
        expect(openedOrders, isEmpty);

        // Session finishes unauthenticated -> pending deep-link is discarded.
        isInitializing = false;
        isAuthenticated = false;
        controller.flushPendingDeepLink();
        expect(controller.pendingDeepLinkOrderId, isNull);
        expect(openedOrders, isEmpty);

        // Tap while authenticated opens immediately.
        isAuthenticated = true;
        gateway.emitNotificationTap(
          PushNotificationPayload.fromRemoteData(
            data: const <String, dynamic>{
              'type': 'ORDER_CANCELLED',
              'order_id': '309',
            },
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(openedOrders, <int>[309]);
      },
    );
  });

  group('MOB-07 KopiKitaApp end-to-end push & deep-link widget tests', () {
    Future<({
      AppConfig config,
      ApiClient apiClient,
      TokenStorage tokenStorage,
      AuthController authController,
      OrderController orderController,
    })> createAppHarness({
      bool restoreNow = true,
      bool loginCustomer = false,
      http.Client? httpClient,
      bool useMockApi = true,
    }) async {
      final config = AppConfig(useMockApi: useMockApi);
      final apiClient = ApiClient(config: config, httpClient: httpClient);
      final tokenStorage = TokenStorage(useMemoryOnly: true);
      final authController = AuthController(
        config: config,
        apiClient: apiClient,
        tokenStorage: tokenStorage,
      );
      final orderController = OrderController(
        repository: OrderRepository(apiClient: apiClient),
        tokenProvider: () => authController.token,
        onUnauthorized: authController.handleUnauthorized,
        onServerTimeUpdated: authController.updateServerTime,
      );

      if (restoreNow) {
        await authController.restoreSession();
      }
      if (loginCustomer) {
        final ok = await authController.login(
          email: 'customer1@kopikita.test',
          password: 'password',
        );
        expect(ok, isTrue);
      }

      return (
        config: config,
        apiClient: apiClient,
        tokenStorage: tokenStorage,
        authController: authController,
        orderController: orderController,
      );
    }

    Future<int> createSampleMockOrder(
      ApiClient apiClient,
      String authToken,
    ) async {
      final created = await apiClient.createOrder(
        token: authToken,
        payload: const <String, dynamic>{
          'outlet_id': 1,
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'menu_id': 1, 'quantity': 1},
          ],
        },
      );
      return created.data.id;
    }

    testWidgets(
      'login registers FCM token, logout unregisters before logout, and second account re-registers',
      (WidgetTester tester) async {
        final harness = await createAppHarness();
        final gateway = FakePushGateway(token: 'fcm_e2e_login_logout_token');
        addTearDown(() {
          harness.orderController.dispose();
          harness.authController.dispose();
        });

        await tester.pumpWidget(
          KopiKitaApp(
            authController: harness.authController,
            orderController: harness.orderController,
            pushGateway: gateway,
          ),
        );
        await tester.pumpAndSettle();

        // Not registered before login.
        expect(harness.apiClient.debugMockDeviceTokenOwners, isEmpty);
        expect(gateway.requestPermissionCalls, 0);

        // Login as customer 1 via UI.
        await tester.ensureVisible(
          find.byKey(const Key('login_demo_fill_button')),
        );
        await tester.tap(find.byKey(const Key('login_demo_fill_button')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('login_submit_button')),
        );
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pumpAndSettle();

        expect(gateway.requestPermissionCalls, 1);
        expect(
          harness
              .apiClient
              .debugMockDeviceTokenOwners['fcm_e2e_login_logout_token'],
          1,
        );

        // Logout via Pengaturan tab + confirmation dialog unregisters device token.
        await tester.tap(find.byKey(const Key('nav_tab_settings')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('logout_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('logout_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('logout_confirm_button')));
        await tester.pumpAndSettle();

        expect(find.text('Masuk ke Akun Pelanggan'), findsOneWidget);
        expect(
          harness.apiClient.debugMockDeviceTokenOwners
              .containsKey('fcm_e2e_login_logout_token'),
          isFalse,
        );

        // Register a second account -> automatically registers device token for new account.
        final registered = await harness.authController.register(
          name: 'Dewi Lestari',
          email: 'dewi.lestari@kopikita.test',
          phoneNumber: '081299887766',
          password: 'Password123!',
        );
        expect(registered, isTrue);
        await tester.pumpAndSettle();

        expect(
          harness
              .apiClient
              .debugMockDeviceTokenOwners['fcm_e2e_login_logout_token'],
          harness.authController.currentUser!.id,
        );
      },
    );

    testWidgets(
      'foreground ORDER_READY and ORDER_CANCELLED show heads-up and refresh OrderController immediately',
      (WidgetTester tester) async {
        final harness = await createAppHarness(loginCustomer: true);
        final gateway = FakePushGateway(token: 'fcm_e2e_foreground_token');
        addTearDown(() {
          harness.orderController.dispose();
          harness.authController.dispose();
        });

        final orderId = await createSampleMockOrder(
          harness.apiClient,
          harness.authController.token!,
        );
        await harness.orderController.loadActiveOrders(forceRefresh: true);
        expect(
          harness.orderController.findOrderById(orderId)?.status,
          OrderStatus.menunggu,
        );

        await tester.pumpWidget(
          KopiKitaApp(
            authController: harness.authController,
            orderController: harness.orderController,
            pushGateway: gateway,
          ),
        );
        await tester.pumpAndSettle();

        // Barista marks order SIAP_DIAMBIL and sends foreground FCM push.
        harness.apiClient.setMockOrderStatus(orderId, OrderStatus.siapDiambil);
        gateway.emitForegroundMessage(
          PushNotificationPayload.fromRemoteData(
            notificationTitle: 'Pesanan Siap Diambil!',
            notificationBody:
                'KopiKita Sudirman Plaza · 1× Es Kopi Susu Gula Aren',
            data: <String, dynamic>{
              'type': 'ORDER_READY',
              'order_id': orderId.toString(),
              'status': 'SIAP_DIAMBIL',
            },
          ),
        );
        await tester.pumpAndSettle();

        expect(gateway.shownHeadsUpNotifications, hasLength(1));
        expect(
          harness.orderController.findOrderById(orderId)?.status,
          OrderStatus.siapDiambil,
        );

        // Barista cancels another order and sends foreground ORDER_CANCELLED push.
        final cancelledOrderId = await createSampleMockOrder(
          harness.apiClient,
          harness.authController.token!,
        );
        await harness.orderController.loadActiveOrders(forceRefresh: true);
        harness.apiClient.setMockOrderStatus(
          cancelledOrderId,
          OrderStatus.dibatalkan,
          cancelReason: 'Mesin espresso sedang dibersihkan',
        );
        gateway.emitForegroundMessage(
          PushNotificationPayload.fromRemoteData(
            notificationTitle: 'Pesanan Dibatalkan',
            notificationBody:
                'KopiKita Sudirman Plaza: Mesin espresso sedang dibersihkan',
            data: <String, dynamic>{
              'type': 'ORDER_CANCELLED',
              'order_id': cancelledOrderId.toString(),
              'status': 'DIBATALKAN',
              'cancel_reason': 'Mesin espresso sedang dibersihkan',
            },
          ),
        );
        await tester.pumpAndSettle();

        expect(gateway.shownHeadsUpNotifications, hasLength(2));
        expect(
          harness.orderController.findOrderById(cancelledOrderId)?.status,
          OrderStatus.dibatalkan,
        );
      },
    );

    testWidgets(
      'foreground local tap & background tap open OrderTicketScreen and avoid duplicate routes when already open',
      (WidgetTester tester) async {
        final harness = await createAppHarness(loginCustomer: true);
        final gateway = FakePushGateway(token: 'fcm_e2e_deeplink_token');
        addTearDown(() {
          harness.orderController.dispose();
          harness.authController.dispose();
        });

        final orderId = await createSampleMockOrder(
          harness.apiClient,
          harness.authController.token!,
        );
        harness.apiClient.setMockOrderStatus(orderId, OrderStatus.siapDiambil);

        await tester.pumpWidget(
          KopiKitaApp(
            authController: harness.authController,
            orderController: harness.orderController,
            pushGateway: gateway,
          ),
        );
        await tester.pumpAndSettle();

        // Foreground message displays heads-up banner; tapping local notification
        // round-trips local JSON payload and opens OrderTicketScreen.
        final foregroundPayload = PushNotificationPayload.fromRemoteData(
          notificationTitle: 'Pesanan Siap Diambil!',
          notificationBody:
              'KopiKita Sudirman Plaza · 1× Es Kopi Susu Gula Aren',
          data: <String, dynamic>{
            'type': 'ORDER_READY',
            'order_id': orderId.toString(),
            'status': 'SIAP_DIAMBIL',
          },
        );
        gateway.emitForegroundMessage(foregroundPayload);
        await tester.pumpAndSettle();
        expect(gateway.shownHeadsUpNotifications, hasLength(1));

        final localTappedPayload = PushNotificationPayload.fromLocalPayloadJson(
          gateway.shownHeadsUpNotifications.single.toLocalPayloadJson(),
        )!;
        gateway.emitNotificationTap(localTappedPayload);
        await tester.pumpAndSettle();
        expect(find.byType(OrderTicketScreen), findsOneWidget);
        expect(find.byKey(const Key('order_ticket_screen')), findsOneWidget);

        // Background tap (onMessageOpenedApp) for the same order_id while already
        // on top refreshes detail without pushing a duplicate route.
        harness.apiClient.setMockOrderStatus(orderId, OrderStatus.selesai);
        gateway.emitNotificationTap(
          PushNotificationPayload.fromRemoteData(
            data: <String, dynamic>{
              'type': 'ORDER_READY',
              'order_id': orderId.toString(),
              'status': 'SELESAI',
            },
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(OrderTicketScreen), findsOneWidget);
        expect(
          harness.orderController.findOrderById(orderId)?.status,
          OrderStatus.selesai,
        );

        // Single back tap returns directly to OutletSelectionScreen (no stacked duplicate).
        await tester.ensureVisible(
          find.byKey(const Key('order_ticket_back_to_catalog_button')),
        );
        await tester.tap(
          find.byKey(const Key('order_ticket_back_to_catalog_button')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(OrderTicketScreen), findsNothing);
        expect(find.text('Pilih Outlet KopiKita'), findsOneWidget);

        // Background tap from home screen opens OrderTicketScreen directly.
        gateway.emitNotificationTap(
          PushNotificationPayload.fromRemoteData(
            data: <String, dynamic>{
              'type': 'ORDER_READY',
              'order_id': orderId.toString(),
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(OrderTicketScreen), findsOneWidget);
      },
    );

    testWidgets(
      'terminated cold-start initial notification waits for restoreSession and opens OrderTicketScreen when authenticated',
      (WidgetTester tester) async {
        final harness = await createAppHarness(restoreNow: false);
        addTearDown(() {
          harness.orderController.dispose();
          harness.authController.dispose();
        });

        // Persist an existing customer session in TokenStorage before cold start.
        final loginResponse = await harness.apiClient.login(
          email: 'customer1@kopikita.test',
          password: 'password',
        );
        await harness.tokenStorage.saveSession(
          token: loginResponse.data.token,
          user: loginResponse.data.user,
        );
        final orderId = await createSampleMockOrder(
          harness.apiClient,
          loginResponse.data.token,
        );
        harness.apiClient.setMockOrderStatus(orderId, OrderStatus.siapDiambil);

        final gateway = FakePushGateway(
          token: 'fcm_e2e_cold_start_auth_token',
          initialNotification: PushNotificationPayload.fromRemoteData(
            data: <String, dynamic>{
              'type': 'ORDER_READY',
              'order_id': orderId.toString(),
            },
          ),
        );

        await tester.pumpWidget(
          KopiKitaApp(
            authController: harness.authController,
            orderController: harness.orderController,
            pushGateway: gateway,
          ),
        );
        await tester.pump();

        // Still initializing splash -> OrderTicketScreen not pushed yet.
        expect(find.text('Memuat sesi KopiKita...'), findsOneWidget);
        expect(find.byType(OrderTicketScreen), findsNothing);

        // Session restores -> syncs token and opens OrderTicketScreen.
        await harness.authController.restoreSession();
        await tester.pumpAndSettle();

        expect(find.byType(OrderTicketScreen), findsOneWidget);
        expect(
          harness
              .apiClient
              .debugMockDeviceTokenOwners['fcm_e2e_cold_start_auth_token'],
          loginResponse.data.user.id,
        );
      },
    );

    testWidgets(
      'terminated cold-start initial notification clears pending deep-link when unauthenticated',
      (WidgetTester tester) async {
        final harness = await createAppHarness(restoreNow: false);
        addTearDown(() {
          harness.orderController.dispose();
          harness.authController.dispose();
        });

        final gateway = FakePushGateway(
          token: 'fcm_e2e_cold_start_guest_token',
          initialNotification: PushNotificationPayload.fromRemoteData(
            data: const <String, dynamic>{
              'type': 'ORDER_READY',
              'order_id': '999',
            },
          ),
        );

        await tester.pumpWidget(
          KopiKitaApp(
            authController: harness.authController,
            orderController: harness.orderController,
            pushGateway: gateway,
          ),
        );
        await tester.pump();

        // Restore finishes unauthenticated -> stays on LoginScreen and clears pending deep-link.
        await harness.authController.restoreSession();
        await tester.pumpAndSettle();

        expect(find.text('Masuk ke Akun Pelanggan'), findsOneWidget);
        expect(find.byType(OrderTicketScreen), findsNothing);

        // Logging in later must NOT open the stale ticket from before login.
        final ok = await harness.authController.login(
          email: 'customer1@kopikita.test',
          password: 'password',
        );
        expect(ok, isTrue);
        await tester.pumpAndSettle();

        expect(find.text('Pilih Outlet KopiKita'), findsOneWidget);
        expect(find.byType(OrderTicketScreen), findsNothing);
      },
    );

    testWidgets(
      'deep-link shows fallback SnackBar without crashing when fetchOrderDetail fails',
      (WidgetTester tester) async {
        final harness = await createAppHarness(loginCustomer: true);
        final gateway = FakePushGateway(token: 'fcm_e2e_missing_order_token');
        addTearDown(() {
          harness.orderController.dispose();
          harness.authController.dispose();
        });

        await tester.pumpWidget(
          KopiKitaApp(
            authController: harness.authController,
            orderController: harness.orderController,
            pushGateway: gateway,
          ),
        );
        await tester.pumpAndSettle();

        // Order ID 99999 does not exist in mock store -> fetchOrderDetail returns null.
        gateway.emitNotificationTap(
          PushNotificationPayload.fromRemoteData(
            data: const <String, dynamic>{
              'type': 'ORDER_READY',
              'order_id': '99999',
            },
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(OrderTicketScreen), findsNothing);
        expect(
          find.text(
            'Gagal membuka detail pesanan. Tarik untuk menyegarkan daftar pesanan.',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
