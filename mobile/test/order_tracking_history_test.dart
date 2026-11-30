import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:mobile/core/config/app_config.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/network/api_exception.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/core/theme/kopikita_theme.dart';
import 'package:mobile/features/auth/controllers/auth_controller.dart';
import 'package:mobile/features/cart/controllers/cart_controller.dart';
import 'package:mobile/features/catalog/controllers/catalog_controller.dart';
import 'package:mobile/features/catalog/data/catalog_repository.dart';
import 'package:mobile/features/navigation/screens/main_shell_screen.dart';
import 'package:mobile/features/orders/controllers/order_controller.dart';
import 'package:mobile/features/orders/data/order_repository.dart';
import 'package:mobile/features/orders/models/order_item_model.dart';
import 'package:mobile/features/orders/models/order_model.dart';
import 'package:mobile/features/orders/models/order_status.dart';
import 'package:mobile/features/orders/screens/order_history_screen.dart';
import 'package:mobile/features/orders/screens/order_ticket_screen.dart';
import 'package:mobile/main.dart';

class _TrackingTestHarness {
  _TrackingTestHarness({
    required this.config,
    required this.apiClient,
    required this.authController,
    required this.catalogController,
    required this.cartController,
    required this.orderController,
  });

  final AppConfig config;
  final ApiClient apiClient;
  final AuthController authController;
  final CatalogController catalogController;
  final CartController cartController;
  final OrderController orderController;

  void dispose() {
    orderController.dispose();
    cartController.dispose();
    catalogController.dispose();
    authController.dispose();
  }
}

Future<_TrackingTestHarness> _createHarness({
  bool useMockApi = true,
  http.Client? httpClient,
}) async {
  final config = AppConfig(useMockApi: useMockApi);
  final apiClient = ApiClient(config: config, httpClient: httpClient);
  final tokenStorage = TokenStorage(useMemoryOnly: true);
  final authController = AuthController(
    config: config,
    apiClient: apiClient,
    tokenStorage: tokenStorage,
  );
  await authController.restoreSession();
  final loggedIn = await authController.login(
    email: 'customer1@kopikita.test',
    password: 'password',
  );
  expect(loggedIn, isTrue);

  final catalogController = CatalogController(
    repository: CatalogRepository(apiClient: apiClient),
    tokenProvider: () => authController.token,
    onUnauthorized: authController.handleUnauthorized,
    onServerTimeUpdated: authController.updateServerTime,
  );
  final cartController = CartController();
  final orderController = OrderController(
    repository: OrderRepository(apiClient: apiClient),
    tokenProvider: () => authController.token,
    onUnauthorized: authController.handleUnauthorized,
    onServerTimeUpdated: authController.updateServerTime,
  );

  return _TrackingTestHarness(
    config: config,
    apiClient: apiClient,
    authController: authController,
    catalogController: catalogController,
    cartController: cartController,
    orderController: orderController,
  );
}

OrderModel _sampleOrder({
  int id = 501,
  String pickupCode = 'K7P9M2',
  OrderStatus status = OrderStatus.menunggu,
  String? cancelReason,
  String? cancelledAt,
  int unitPrice = 22000,
  int quantity = 2,
}) {
  final subtotal = unitPrice * quantity;
  return OrderModel(
    id: id,
    outletId: 1,
    outlet: const OrderOutletSummary(
      id: 1,
      code: 'OUT-01',
      name: 'KopiKita Sudirman Plaza',
      locationDetail: 'Lobby Utara, Gedung Sudirman Plaza',
    ),
    pickupCode: pickupCode,
    pickupDate: '2026-11-25',
    status: status,
    totalAmount: subtotal,
    customerNote: 'Es sedikit',
    cancelReason: cancelReason,
    cancelledAt: cancelledAt,
    createdAt: '2026-11-25T08:05:12+07:00',
    items: <OrderItemModel>[
      OrderItemModel(
        id: 1,
        menuId: 1,
        menuNameSnapshot: 'Es Kopi Susu Gula Aren',
        unitPriceSnapshot: unitPrice,
        quantity: quantity,
        subtotal: subtotal,
      ),
    ],
  );
}

void main() {
  setUpAll(() {
    KopiKitaTypography.useRuntimeGoogleFonts = false;
  });

  group('MOB-05 Unit tests — WIB formatting, detail & cancel API contracts',
      () {
    test('OrderModel formats createdAt and cancelledAt accurately in WIB (UTC+7)',
        () {
      final order = _sampleOrder(
        status: OrderStatus.dibatalkan,
        cancelReason: 'Salah pilih outlet',
        cancelledAt: '2026-11-25T02:15:00Z', // 09.15 WIB
      );

      expect(order.formattedCreatedAtWib, '25 Nov 2026, 08.05 WIB');
      expect(order.formattedCancelledAtWib, '25 Nov 2026, 09.15 WIB');
    });

    test(
        'ApiClient.getOrderDetail and cancelOrder match Laravel/OpenAPI contracts',
        () async {
      final capturedRequests = <http.Request>[];
      final mockClient = MockClient((http.Request request) async {
        capturedRequests.add(request);
        if (request.method == 'GET' && request.url.path == '/api/v1/orders/501') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Detail pesanan berhasil dimuat',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T08:10:00+07:00',
              },
              'data': <String, dynamic>{
                'id': 501,
                'pickup_code': 'K7P9M2',
                'pickup_date': '2026-11-25',
                'status': 'DIPROSES',
                'total_amount': 44000,
                'created_at': '2026-11-25T08:05:12+07:00',
                'outlet': <String, dynamic>{
                  'id': 1,
                  'code': 'OUT-01',
                  'name': 'KopiKita Sudirman Plaza',
                },
                'items': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'menu_id': 1,
                    'menu_name': 'Es Kopi Susu Gula Aren',
                    'unit_price': 22000,
                    'quantity': 2,
                    'subtotal': 44000,
                  },
                ],
              },
            }),
            200,
          );
        }

        if (request.method == 'POST' &&
            request.url.path == '/api/v1/orders/501/cancel') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['cancel_reason'], 'Salah pilih outlet');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': false,
              'error': <String, dynamic>{
                'code': 'ORDER_CANNOT_BE_CANCELLED',
                'message':
                    "Pesanan tidak dapat dibatalkan karena status saat ini sudah 'DIPROSES'.",
                'details': <String, dynamic>{
                  'current_status': 'DIPROSES',
                  'allowed_status_for_cancel': 'MENUNGGU',
                },
              },
            }),
            422,
          );
        }

        return http.Response('Not found', 404);
      });

      final client = ApiClient(
        config: AppConfig(
          apiBaseUrl: 'http://localhost:8000/api/v1',
          useMockApi: false,
        ),
        httpClient: mockClient,
      );

      final detail = await client.getOrderDetail(
        token: 'token_abc',
        orderId: 501,
      );
      expect(detail.data.status, OrderStatus.diproses);
      expect(capturedRequests.first.headers['Authorization'], 'Bearer token_abc');

      await expectLater(
        client.cancelOrder(
          token: 'token_abc',
          orderId: 501,
          cancelReason: '  Salah pilih outlet  ',
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'ORDER_CANNOT_BE_CANCELLED')
              .having((e) => e.statusCode, 'statusCode', 422),
        ),
      );
    });

    test('In-app mock cancelOrder enforces 5-char minimum cancel_reason',
        () async {
      final apiClient = ApiClient(config: AppConfig(useMockApi: true));
      final login = await apiClient.login(
        email: 'customer1@kopikita.test',
        password: 'password',
      );
      final token = login.data.token;

      final created = await apiClient.createOrder(
        token: token,
        payload: <String, dynamic>{
          'outlet_id': 1,
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'menu_id': 1, 'quantity': 1},
          ],
        },
      );

      await expectLater(
        apiClient.cancelOrder(
          token: token,
          orderId: created.data.id,
          cancelReason: 'batal', // Wait: 'batal' is 5 chars; test 'abc' (3 chars)
        ),
        completes,
      );

      final second = await apiClient.createOrder(
        token: token,
        payload: <String, dynamic>{
          'outlet_id': 1,
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'menu_id': 1, 'quantity': 1},
          ],
        },
      );

      await expectLater(
        apiClient.cancelOrder(
          token: token,
          orderId: second.data.id,
          cancelReason: 'abc',
        ),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'VALIDATION_ERROR'),
        ),
      );
    });
  });

  group('MOB-05 Widget tests — Live polling stepper, cancel & history snapshot',
      () {
    testWidgets(
        '4-stage stepper auto-polls MENUNGGU -> DIPROSES -> SIAP_DIAMBIL -> SELESAI and stops polling at terminal status',
        (WidgetTester tester) async {
      var detailPollCount = 0;
      final statuses = <OrderStatus>[
        OrderStatus.diproses,
        OrderStatus.siapDiambil,
        OrderStatus.selesai,
      ];

      final mockClient = MockClient((http.Request request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/auth/login')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Login berhasil',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T08:05:00+07:00',
              },
              'data': <String, dynamic>{
                'token': 'poll_token',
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
        if (request.method == 'GET' && path.endsWith('/orders/501')) {
          final nextStatus = detailPollCount < statuses.length
              ? statuses[detailPollCount]
              : OrderStatus.selesai;
          detailPollCount++;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'OK',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T08:06:00+07:00',
              },
              'data': <String, dynamic>{
                'id': 501,
                'pickup_code': 'K7P9M2',
                'pickup_date': '2026-11-25',
                'status': nextStatus.apiValue,
                'total_amount': 44000,
                'created_at': '2026-11-25T08:05:12+07:00',
                'outlet': <String, dynamic>{
                  'id': 1,
                  'code': 'OUT-01',
                  'name': 'KopiKita Sudirman Plaza',
                },
                'items': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'menu_id': 1,
                    'menu_name_snapshot': 'Es Kopi Susu Gula Aren',
                    'unit_price_snapshot': 22000,
                    'quantity': 2,
                    'subtotal': 44000,
                  },
                ],
              },
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final harness = await _createHarness(
        useMockApi: false,
        httpClient: mockClient,
      );
      final initialOrder = _sampleOrder(status: OrderStatus.menunggu);
      harness.orderController.upsertOrder(initialOrder);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildKopiKitaLightTheme(),
          home: OrderTicketScreen(
            authController: harness.authController,
            orderController: harness.orderController,
            order: initialOrder,
            pollingInterval: const Duration(seconds: 5),
            enableAutoPolling: true,
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('order_status_stepper')), findsOneWidget);
      expect(find.byKey(const Key('order_polling_indicator')), findsOneWidget);
      expect(find.byKey(const Key('order_ticket_cancel_button')), findsOneWidget);
      expect(
        find.byKey(const Key('order_step_current_badge_MENUNGGU')),
        findsOneWidget,
      );

      // Poll 1 -> DIPROSES (cancel button disappears)
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(detailPollCount, 1);
      expect(
        find.byKey(const Key('order_status_badge_DIPROSES')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('order_ticket_cancel_button')), findsNothing);
      expect(find.byKey(const Key('order_polling_indicator')), findsOneWidget);

      // Poll 2 -> SIAP_DIAMBIL
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(detailPollCount, 2);
      expect(
        find.byKey(const Key('order_status_badge_SIAP_DIAMBIL')),
        findsOneWidget,
      );

      // Poll 3 -> SELESAI (polling stops completely)
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(detailPollCount, 3);
      expect(
        find.byKey(const Key('order_status_badge_SELESAI')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('order_polling_indicator')), findsNothing);

      // Wait another 10s and confirm ZERO additional poll requests were made.
      await tester.pump(const Duration(seconds: 10));
      expect(detailPollCount, 3);
      expect(harness.orderController.activeOrders, isEmpty);
      expect(harness.orderController.historyOrders, hasLength(1));

      harness.dispose();
    });

    testWidgets(
        'manual refresh button updates status immediately without waiting for poll timer',
        (WidgetTester tester) async {
      final harness = await _createHarness();
      final created = await harness.apiClient.createOrder(
        token: harness.authController.token!,
        payload: <String, dynamic>{
          'outlet_id': 1,
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'menu_id': 1, 'quantity': 1},
          ],
        },
      );
      harness.orderController.upsertOrder(created.data);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildKopiKitaLightTheme(),
          home: OrderTicketScreen(
            authController: harness.authController,
            orderController: harness.orderController,
            order: created.data,
            enableAutoPolling: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      harness.apiClient.setMockOrderStatus(
        created.data.id,
        OrderStatus.siapDiambil,
      );

      await tester.tap(find.byKey(const Key('order_ticket_refresh_button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('order_status_badge_SIAP_DIAMBIL')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('order_ticket_cancel_button')), findsNothing);

      harness.dispose();
    });

    testWidgets(
        'customer cancels MENUNGGU order with validated reason, moves to history, and stops polling (BR-01)',
        (WidgetTester tester) async {
      final harness = await _createHarness();
      final created = await harness.apiClient.createOrder(
        token: harness.authController.token!,
        payload: <String, dynamic>{
          'outlet_id': 1,
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'menu_id': 1, 'quantity': 1},
          ],
        },
      );
      harness.orderController.upsertOrder(created.data);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildKopiKitaLightTheme(),
          home: OrderTicketScreen(
            authController: harness.authController,
            orderController: harness.orderController,
            order: created.data,
            pollingInterval: const Duration(seconds: 7),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('order_ticket_cancel_button')),
      );
      await tester.tap(find.byKey(const Key('order_ticket_cancel_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('cancel_order_dialog')), findsOneWidget);

      // Submitting empty/short reason shows validation error and keeps dialog open.
      await tester.enterText(
        find.byKey(const Key('cancel_reason_field')),
        'abc',
      );
      await tester.tap(
        find.byKey(const Key('cancel_order_dialog_confirm_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Alasan pembatalan minimal 5 karakter.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('cancel_order_dialog')), findsOneWidget);

      // Selecting quick reason chip fills valid reason and submits cancellation.
      await tester.tap(find.byKey(const Key('cancel_reason_chip_0')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('cancel_order_dialog_confirm_button')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('cancel_order_dialog')), findsNothing);
      expect(
        find.byKey(const Key('order_status_badge_DIBATALKAN')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('order_stepper_cancelled_card')),
        findsOneWidget,
      );
      expect(find.text('Alasan: Salah pilih outlet'), findsOneWidget);
      expect(find.byKey(const Key('order_ticket_cancel_button')), findsNothing);
      expect(harness.orderController.activeOrders, isEmpty);
      expect(harness.orderController.historyOrders, hasLength(1));

      harness.dispose();
    });

    testWidgets(
        'handles race-condition conflict when barista starts processing before cancel confirmation (BR-01)',
        (WidgetTester tester) async {
      final harness = await _createHarness();
      final created = await harness.apiClient.createOrder(
        token: harness.authController.token!,
        payload: <String, dynamic>{
          'outlet_id': 1,
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'menu_id': 1, 'quantity': 1},
          ],
        },
      );
      harness.orderController.upsertOrder(created.data);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildKopiKitaLightTheme(),
          home: OrderTicketScreen(
            authController: harness.authController,
            orderController: harness.orderController,
            order: created.data,
            enableAutoPolling: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('order_ticket_cancel_button')),
      );
      await tester.tap(find.byKey(const Key('order_ticket_cancel_button')));
      await tester.pumpAndSettle();

      // Barista moves order to DIPROSES while customer is in confirmation dialog.
      harness.apiClient.setMockOrderStatus(
        created.data.id,
        OrderStatus.diproses,
      );

      await tester.tap(find.byKey(const Key('cancel_reason_chip_0')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('cancel_order_dialog_confirm_button')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('order_ticket_feedback_banner')),
        findsOneWidget,
      );
      expect(
        find.text(
          'Pesanan sudah mulai diproses oleh barista dan tidak dapat dibatalkan.',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('order_status_badge_DIPROSES')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('order_ticket_cancel_button')), findsNothing);

      harness.dispose();
    });

    testWidgets(
        'OrderHistoryScreen renders Active & History tabs with immutable BR-05 snapshot prices at 375x812 Light & Dark Mode',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final mockClient = MockClient((http.Request request) async {
        final path = request.url.path;
        final scope = request.url.queryParameters['scope'];
        if (request.method == 'POST' && path.endsWith('/auth/login')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Login berhasil',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T10:00:00+07:00',
              },
              'data': <String, dynamic>{
                'token': 'history_token',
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
        if (request.method == 'GET' && path.endsWith('/outlets')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'OK',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T10:00:00+07:00',
              },
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 1,
                  'code': 'OUT-01',
                  'name': 'KopiKita Sudirman Plaza',
                  'location_detail': 'Lobby Utara',
                  'open_time': '07:00:00',
                  'close_time': '17:00:00',
                  'is_open_now': true,
                },
              ],
            }),
            200,
          );
        }
        if (request.method == 'GET' && path.endsWith('/categories')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'OK',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T10:00:00+07:00',
              },
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 1,
                  'slug': 'kopi-susu',
                  'name': 'Kopi Susu',
                  'icon': 'coffee',
                  'sort_order': 1,
                },
              ],
            }),
            200,
          );
        }
        if (request.method == 'GET' &&
            path.endsWith('/orders') &&
            scope == 'active') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'OK',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T10:00:00+07:00',
              },
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 601,
                  'pickup_code': 'ACT111',
                  'pickup_date': '2026-11-25',
                  'status': 'DIPROSES',
                  'total_amount': 24000,
                  'created_at': '2026-11-25T09:50:00+07:00',
                  'outlet': <String, dynamic>{
                    'id': 1,
                    'code': 'OUT-01',
                    'name': 'KopiKita Sudirman Plaza',
                  },
                  'items': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'menu_id': 2,
                      'menu_name_snapshot': 'Kopi Susu Pandan',
                      'unit_price_snapshot': 24000,
                      'quantity': 1,
                      'subtotal': 24000,
                    },
                  ],
                },
              ],
            }),
            200,
          );
        }
        if (request.method == 'GET' &&
            path.endsWith('/orders') &&
            scope == 'history') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'OK',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T10:00:00+07:00',
              },
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 602,
                  'pickup_code': 'HIS222',
                  'pickup_date': '2026-11-24',
                  'status': 'SELESAI',
                  // Immutable old price (Rp 19.000/porsi) preserved even after catalog price changed (BR-05).
                  'total_amount': 38000,
                  'created_at': '2026-11-24T08:15:00+07:00',
                  'outlet': <String, dynamic>{
                    'id': 1,
                    'code': 'OUT-01',
                    'name': 'KopiKita Sudirman Plaza',
                  },
                  'items': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'menu_id': 1,
                      'menu_name_snapshot': 'Es Kopi Susu Gula Aren (Lama)',
                      'unit_price_snapshot': 19000,
                      'quantity': 2,
                      'subtotal': 38000,
                    },
                  ],
                },
              ],
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final harness = await _createHarness(
        useMockApi: false,
        httpClient: mockClient,
      );

      await tester.pumpWidget(
        KopiKitaApp(
          authController: harness.authController,
          catalogController: harness.catalogController,
          cartController: harness.cartController,
          orderController: harness.orderController,
        ),
      );
      await tester.pumpAndSettle();

      // Open Status tab via bottom NavigationBar.
      await tester.tap(find.byKey(const Key('nav_tab_status')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('order_history_screen')), findsOneWidget);
      expect(find.text('Aktif (1)'), findsOneWidget);
      expect(find.text('Riwayat (1)'), findsOneWidget);
      expect(find.byKey(const Key('order_history_card_601')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Switch to History tab & verify BR-05 immutable snapshot prices.
      await tester.tap(find.byKey(const Key('orders_tab_history')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('order_history_card_602')), findsOneWidget);
      expect(find.text('Es Kopi Susu Gula Aren (Lama)'), findsOneWidget);
      expect(find.text('Rp 19.000 / porsi'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('order_history_total_602')))
            .data,
        'Rp 38.000',
      );

      // Switch to Dark Mode via Pengaturan tab and return cleanly without overflow.
      await tester.tap(find.byKey(const Key('nav_tab_settings')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('theme_option_dark')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('theme_option_dark')));
      await tester.pumpAndSettle();
      expect(harness.authController.themeMode, ThemeMode.dark);
      await tester.tap(find.byKey(const Key('nav_tab_status')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Tap history order card -> opens OrderTicketScreen with no polling & no cancel button.
      await tester.tap(find.byKey(const Key('order_history_card_602')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('order_ticket_screen')), findsOneWidget);
      expect(find.byKey(const Key('order_polling_indicator')), findsNothing);
      expect(find.byKey(const Key('order_ticket_cancel_button')), findsNothing);
      expect(find.text('Kembali ke Daftar Pesanan'), findsOneWidget);
      expect(tester.takeException(), isNull);

      harness.dispose();
    });

    testWidgets(
        'BUG 2 regression: manual refreshes never stack auto-poll timers or double-poll rate',
        (WidgetTester tester) async {
      var detailPollCount = 0;

      final mockClient = MockClient((http.Request request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/auth/login')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Login berhasil',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T08:05:00+07:00',
              },
              'data': <String, dynamic>{
                'token': 'no_stack_token',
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
        if (request.method == 'GET' && path.endsWith('/orders/501')) {
          detailPollCount++;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'OK',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T08:06:00+07:00',
              },
              'data': <String, dynamic>{
                'id': 501,
                'pickup_code': 'K7P9M2',
                'pickup_date': '2026-11-25',
                'status': 'MENUNGGU',
                'total_amount': 44000,
                'created_at': '2026-11-25T08:05:12+07:00',
                'outlet': <String, dynamic>{
                  'id': 1,
                  'code': 'OUT-01',
                  'name': 'KopiKita Sudirman Plaza',
                },
                'items': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'menu_id': 1,
                    'menu_name_snapshot': 'Es Kopi Susu Gula Aren',
                    'unit_price_snapshot': 22000,
                    'quantity': 2,
                    'subtotal': 44000,
                  },
                ],
              },
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final harness = await _createHarness(
        useMockApi: false,
        httpClient: mockClient,
      );
      final initialOrder = _sampleOrder(status: OrderStatus.menunggu);
      harness.orderController.upsertOrder(initialOrder);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildKopiKitaLightTheme(),
          home: OrderTicketScreen(
            authController: harness.authController,
            orderController: harness.orderController,
            order: initialOrder,
            pollingInterval: const Duration(seconds: 5),
            enableAutoPolling: true,
          ),
        ),
      );
      await tester.pump();

      // Tap manual refresh 3 times with 1s gaps while auto-polling is enabled.
      for (int i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(find.byKey(const Key('order_ticket_refresh_button')));
        await tester.pumpAndSettle();
      }
      expect(detailPollCount, 3);

      // Advance 5s: strictly 1 auto-poll must fire (not 3x or 4x).
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(detailPollCount, 4);

      // Advance another 5s: strictly 1 more auto-poll fires.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(detailPollCount, 5);

      harness.dispose();
    });

    testWidgets(
        'BUG 2 regression: out-of-order stale MENUNGGU response never regresses DIPROSES or re-shows cancel button',
        (WidgetTester tester) async {
      var detailRequestNum = 0;
      final staleCompleter = Completer<http.Response>();

      String orderPayload(String status) => jsonEncode(<String, dynamic>{
            'success': true,
            'message': 'OK',
            'meta': <String, dynamic>{
              'server_time': '2026-11-25T08:06:00+07:00',
            },
            'data': <String, dynamic>{
              'id': 501,
              'pickup_code': 'K7P9M2',
              'pickup_date': '2026-11-25',
              'status': status,
              'total_amount': 44000,
              'created_at': '2026-11-25T08:05:12+07:00',
              'outlet': <String, dynamic>{
                'id': 1,
                'code': 'OUT-01',
                'name': 'KopiKita Sudirman Plaza',
              },
              'items': <Map<String, dynamic>>[
                <String, dynamic>{
                  'menu_id': 1,
                  'menu_name_snapshot': 'Es Kopi Susu Gula Aren',
                  'unit_price_snapshot': 22000,
                  'quantity': 2,
                  'subtotal': 44000,
                },
              ],
            },
          });

      final mockClient = MockClient((http.Request request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/auth/login')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Login berhasil',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T08:05:00+07:00',
              },
              'data': <String, dynamic>{
                'token': 'out_of_order_token',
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
        if (request.method == 'GET' && path.endsWith('/orders/501')) {
          detailRequestNum++;
          if (detailRequestNum == 1) {
            return staleCompleter.future;
          }
          return http.Response(orderPayload('DIPROSES'), 200);
        }
        return http.Response('Not found', 404);
      });

      final harness = await _createHarness(
        useMockApi: false,
        httpClient: mockClient,
      );
      final initialOrder = _sampleOrder(status: OrderStatus.menunggu);
      harness.orderController.upsertOrder(initialOrder);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildKopiKitaLightTheme(),
          home: OrderTicketScreen(
            authController: harness.authController,
            orderController: harness.orderController,
            order: initialOrder,
            enableAutoPolling: false,
          ),
        ),
      );
      await tester.pump();

      // Request #1 starts and hangs; Request #2 finishes faster with DIPROSES.
      final slowFuture = harness.orderController.fetchOrderDetail(501);
      await harness.orderController.fetchOrderDetail(501);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('order_status_badge_DIPROSES')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('order_ticket_cancel_button')), findsNothing);

      // Slow Request #1 finally arrives with stale MENUNGGU.
      staleCompleter.complete(http.Response(orderPayload('MENUNGGU'), 200));
      await slowFuture;
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('order_status_badge_DIPROSES')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('order_ticket_cancel_button')), findsNothing);

      // Direct monotonic BR-02 upsert guard also blocks status regression.
      harness.orderController.upsertOrder(
        _sampleOrder(status: OrderStatus.menunggu),
      );
      await tester.pumpAndSettle();
      expect(
        harness.orderController.findOrderById(501)?.status,
        OrderStatus.diproses,
      );
      expect(find.byKey(const Key('order_ticket_cancel_button')), findsNothing);

      harness.dispose();
    });

    testWidgets(
        'BUG 1 regression: external terminal transition stops polling immediately with zero leaked timers or nested setState',
        (WidgetTester tester) async {
      var detailPollCount = 0;
      final pollCompleter = Completer<http.Response>();

      final mockClient = MockClient((http.Request request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/auth/login')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Login berhasil',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T08:05:00+07:00',
              },
              'data': <String, dynamic>{
                'token': 'bug1_token',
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
        if (request.method == 'GET' && path.endsWith('/orders/501')) {
          detailPollCount++;
          return pollCompleter.future;
        }
        return http.Response('Not found', 404);
      });

      final harness = await _createHarness(
        useMockApi: false,
        httpClient: mockClient,
      );
      final initialOrder = _sampleOrder(status: OrderStatus.menunggu);
      harness.orderController.upsertOrder(initialOrder);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildKopiKitaLightTheme(),
          home: OrderTicketScreen(
            authController: harness.authController,
            orderController: harness.orderController,
            order: initialOrder,
            pollingInterval: const Duration(seconds: 5),
            enableAutoPolling: true,
          ),
        ),
      );
      await tester.pump();

      // Advance 5s so poll #1 is in-flight.
      await tester.pump(const Duration(seconds: 5));
      expect(detailPollCount, 1);

      // While poll #1 is awaiting, controller receives terminal SELESAI externally.
      harness.orderController.upsertOrder(
        _sampleOrder(status: OrderStatus.selesai),
      );
      await tester.pump();

      expect(
        find.byKey(const Key('order_status_badge_SELESAI')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('order_polling_indicator')), findsNothing);
      expect(tester.takeException(), isNull);

      // Resolve in-flight poll #1 even with an older active payload; guard keeps SELESAI & stops polling.
      pollCompleter.complete(
        http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'message': 'OK',
            'meta': <String, dynamic>{
              'server_time': '2026-11-25T08:06:00+07:00',
            },
            'data': <String, dynamic>{
              'id': 501,
              'pickup_code': 'K7P9M2',
              'pickup_date': '2026-11-25',
              'status': 'DIPROSES',
              'total_amount': 44000,
              'created_at': '2026-11-25T08:05:12+07:00',
              'outlet': <String, dynamic>{
                'id': 1,
                'code': 'OUT-01',
                'name': 'KopiKita Sudirman Plaza',
              },
              'items': const <Map<String, dynamic>>[],
            },
          }),
          200,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('order_status_badge_SELESAI')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('order_polling_indicator')), findsNothing);
      expect(tester.takeException(), isNull);

      // Advance 15s and confirm ZERO additional requests were fired.
      await tester.pump(const Duration(seconds: 15));
      expect(detailPollCount, 1);

      harness.dispose();
    });

    testWidgets(
        'OutletSelectionScreen auto-refreshes active orders every 5s and stops polling when empty',
        (WidgetTester tester) async {
      var activePollCount = 0;

      Map<String, dynamic> orderJson(String status) => <String, dynamic>{
            'id': 701,
            'pickup_code': 'HOM701',
            'pickup_date': '2026-11-25',
            'status': status,
            'total_amount': 24000,
            'created_at': '2026-11-25T09:50:00+07:00',
            'outlet': <String, dynamic>{
              'id': 1,
              'code': 'OUT-01',
              'name': 'KopiKita Sudirman Plaza',
            },
            'items': <Map<String, dynamic>>[
              <String, dynamic>{
                'menu_id': 2,
                'menu_name_snapshot': 'Kopi Susu Pandan',
                'unit_price_snapshot': 24000,
                'quantity': 1,
                'subtotal': 24000,
              },
            ],
          };

      final mockClient = MockClient((http.Request request) async {
        final path = request.url.path;
        final scope = request.url.queryParameters['scope'];
        if (request.method == 'POST' && path.endsWith('/auth/login')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Login berhasil',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T10:00:00+07:00',
              },
              'data': <String, dynamic>{
                'token': 'home_poll_token',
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
        if (request.method == 'GET' && path.endsWith('/outlets')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'OK',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T10:00:00+07:00',
              },
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 1,
                  'code': 'OUT-01',
                  'name': 'KopiKita Sudirman Plaza',
                  'location_detail': 'Lobby Utara',
                  'open_time': '07:00:00',
                  'close_time': '17:00:00',
                  'is_open_now': true,
                },
              ],
            }),
            200,
          );
        }
        if (request.method == 'GET' && path.endsWith('/categories')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'OK',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T10:00:00+07:00',
              },
              'data': const <Map<String, dynamic>>[],
            }),
            200,
          );
        }
        if (request.method == 'GET' &&
            path.endsWith('/orders') &&
            scope == 'active') {
          activePollCount++;
          final data = activePollCount == 1
              ? <Map<String, dynamic>>[orderJson('MENUNGGU')]
              : activePollCount == 2
                  ? <Map<String, dynamic>>[orderJson('DIPROSES')]
                  : const <Map<String, dynamic>>[];
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'OK',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T10:00:00+07:00',
              },
              'data': data,
            }),
            200,
          );
        }
        if (request.method == 'GET' &&
            path.endsWith('/orders') &&
            scope == 'history') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'OK',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T10:00:00+07:00',
              },
              'data': <Map<String, dynamic>>[orderJson('SELESAI')],
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final harness = await _createHarness(
        useMockApi: false,
        httpClient: mockClient,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildKopiKitaLightTheme(),
          home: MainShellScreen(
            authController: harness.authController,
            catalogController: harness.catalogController,
            cartController: harness.cartController,
            orderController: harness.orderController,
            initialTabIndex: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(activePollCount, 1);
      expect(find.byKey(const Key('nav_status_badge')), findsOneWidget);
      expect(
        find.byKey(const Key('order_status_badge_MENUNGGU')),
        findsOneWidget,
      );

      // 5s later: status updates to DIPROSES automatically.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(activePollCount, 2);
      expect(
        find.byKey(const Key('order_status_badge_DIPROSES')),
        findsOneWidget,
      );

      // 5s later: order completed -> badge hides, active list empties, and syncs history.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(activePollCount, 3);
      expect(find.byKey(const Key('nav_status_badge')), findsNothing);
      expect(harness.orderController.historyOrders, hasLength(1));

      // 10s later: zero extra polls because activeOrders is empty.
      await tester.pump(const Duration(seconds: 10));
      expect(activePollCount, 3);

      harness.dispose();
    });

    testWidgets(
        'OrderHistoryScreen force-refreshes on open, polls every 5s, moves completed order to Riwayat, and stops when empty',
        (WidgetTester tester) async {
      var activePollCount = 0;

      Map<String, dynamic> orderJson(String status) => <String, dynamic>{
            'id': 801,
            'pickup_code': 'HIS801',
            'pickup_date': '2026-11-25',
            'status': status,
            'total_amount': 24000,
            'created_at': '2026-11-25T09:50:00+07:00',
            'outlet': <String, dynamic>{
              'id': 1,
              'code': 'OUT-01',
              'name': 'KopiKita Sudirman Plaza',
            },
            'items': <Map<String, dynamic>>[
              <String, dynamic>{
                'menu_id': 2,
                'menu_name_snapshot': 'Kopi Susu Pandan',
                'unit_price_snapshot': 24000,
                'quantity': 1,
                'subtotal': 24000,
              },
            ],
          };

      final mockClient = MockClient((http.Request request) async {
        final path = request.url.path;
        final scope = request.url.queryParameters['scope'];
        if (request.method == 'POST' && path.endsWith('/auth/login')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Login berhasil',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T10:00:00+07:00',
              },
              'data': <String, dynamic>{
                'token': 'hist_poll_token',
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
        if (request.method == 'GET' &&
            path.endsWith('/orders') &&
            scope == 'active') {
          activePollCount++;
          final data = activePollCount == 1
              ? <Map<String, dynamic>>[orderJson('DIPROSES')]
              : const <Map<String, dynamic>>[];
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'OK',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T10:00:00+07:00',
              },
              'data': data,
            }),
            200,
          );
        }
        if (request.method == 'GET' &&
            path.endsWith('/orders') &&
            scope == 'history') {
          final data = activePollCount <= 1
              ? const <Map<String, dynamic>>[]
              : <Map<String, dynamic>>[orderJson('SELESAI')];
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'OK',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T10:00:00+07:00',
              },
              'data': data,
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final harness = await _createHarness(
        useMockApi: false,
        httpClient: mockClient,
      );
      // Pre-populate cached active order (MENUNGGU) so test proves open forces fresh fetch.
      harness.orderController.upsertOrder(
        _sampleOrder(id: 801, pickupCode: 'HIS801', status: OrderStatus.menunggu),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildKopiKitaLightTheme(),
          home: OrderHistoryScreen(
            authController: harness.authController,
            orderController: harness.orderController,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Forced fresh fetch upgraded cached MENUNGGU -> DIPROSES.
      expect(activePollCount, 1);
      expect(
        find.byKey(const Key('order_status_badge_DIPROSES')),
        findsOneWidget,
      );
      expect(find.text('Aktif (1)'), findsOneWidget);
      expect(find.text('Riwayat (0)'), findsOneWidget);

      // 5s later: active list becomes empty and history updates automatically.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(activePollCount, 2);
      expect(find.text('Aktif (0)'), findsOneWidget);
      expect(find.text('Riwayat (1)'), findsOneWidget);

      // 10s later: polling stopped with zero further requests.
      await tester.pump(const Duration(seconds: 10));
      expect(activePollCount, 2);

      harness.dispose();
    });
  });
}
