import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:mobile/core/config/app_config.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/network/api_exception.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/features/auth/controllers/auth_controller.dart';
import 'package:mobile/features/notifications/data/device_token_repository.dart';
import 'package:mobile/features/notifications/data/push_gateway.dart';
import 'package:mobile/features/notifications/models/device_token_model.dart';
import 'package:mobile/features/notifications/models/push_notification_payload.dart';

void main() {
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
}
