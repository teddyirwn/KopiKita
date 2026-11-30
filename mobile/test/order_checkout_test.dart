import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:mobile/features/catalog/models/category_model.dart';
import 'package:mobile/features/catalog/models/menu_model.dart';
import 'package:mobile/features/catalog/models/outlet_model.dart';
import 'package:mobile/features/orders/controllers/order_controller.dart';
import 'package:mobile/features/orders/data/order_repository.dart';
import 'package:mobile/features/orders/models/checkout_error.dart';
import 'package:mobile/features/orders/models/order_item_model.dart';
import 'package:mobile/features/orders/models/order_model.dart';
import 'package:mobile/features/orders/models/order_status.dart';
import 'package:mobile/main.dart';

class _CheckoutTestHarness {
  _CheckoutTestHarness({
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

Future<_CheckoutTestHarness> _createAuthenticatedHarness({
  bool useMockApi = true,
  http.Client? httpClient,
  Map<int, bool>? mockOutletOpenOverrides,
  Set<String>? mockUnavailableKeys,
}) async {
  final config = AppConfig(useMockApi: useMockApi);
  final apiClient = ApiClient(
    config: config,
    httpClient: httpClient,
    mockOutletOpenOverrides: mockOutletOpenOverrides,
    mockUnavailableKeys: mockUnavailableKeys,
  );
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

  return _CheckoutTestHarness(
    config: config,
    apiClient: apiClient,
    authController: authController,
    catalogController: catalogController,
    cartController: cartController,
    orderController: orderController,
  );
}

const OutletModel _outlet1 = OutletModel(
  id: 1,
  code: 'OUT-01',
  name: 'KopiKita Sudirman Plaza',
  locationDetail: 'Lobby Utara, Gedung Sudirman Plaza',
  isOpenNow: true,
);

const CategoryModel _kopiSusuCategory = CategoryModel(
  id: 1,
  slug: 'kopi-susu',
  name: 'Kopi Susu',
  icon: 'coffee',
  sortOrder: 1,
);

const MenuModel _menuAren = MenuModel(
  id: 1,
  code: 'MN-01',
  name: 'Es Kopi Susu Gula Aren',
  description: 'Espresso house blend, susu segar, dan gula aren organik.',
  basePrice: 22000,
  imageUrl: null,
  isAvailable: true,
  category: _kopiSusuCategory,
);

const MenuModel _menuPandan = MenuModel(
  id: 2,
  code: 'MN-02',
  name: 'Kopi Susu Pandan',
  description: 'Kopi susu creamy dengan sirup ekstrak pandan alami.',
  basePrice: 24000,
  imageUrl: null,
  isAvailable: true,
  category: _kopiSusuCategory,
);

void main() {
  setUpAll(() {
    KopiKitaTypography.useRuntimeGoogleFonts = false;
  });

  group('MOB-04 Order models, CheckoutError, Cart updates & Mock API unit tests',
      () {
    test(
        'OrderModel & OrderItemModel parse both OpenAPI/Mock and Laravel Resource schemas',
        () {
      final mockApiOrder = OrderModel.fromJson(<String, dynamic>{
        'id': 104,
        'outlet_id': 1,
        'outlet': <String, dynamic>{
          'id': 1,
          'code': 'OUT-01',
          'name': 'KopiKita Sudirman Plaza',
        },
        'pickup_code': 'k7p9m2',
        'pickup_date': '2026-11-24',
        'status': 'MENUNGGU',
        'total_amount': 72000,
        'customer_note': '  Es sedikit saja  ',
        'created_at': '2026-11-24T08:05:12+07:00',
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'menu_id': 1,
            'menu_name_snapshot': 'Es Kopi Susu Gula Aren',
            'unit_price_snapshot': 22000,
            'quantity': 2,
            'subtotal': 44000,
          },
          <String, dynamic>{
            'menu_id': 12,
            'menu_name_snapshot': 'Smoked Beef & Cheese Sandwich',
            'unit_price_snapshot': 28000,
            'quantity': 1,
            'subtotal': 28000,
          },
        ],
      });

      expect(mockApiOrder.pickupCode, 'K7P9M2');
      expect(mockApiOrder.status, OrderStatus.menunggu);
      expect(mockApiOrder.totalQuantity, 3);
      expect(mockApiOrder.customerNote, 'Es sedikit saja');
      expect(mockApiOrder.formattedCreatedAtWib, '24 Nov 2026, 08.05 WIB');
      expect(mockApiOrder.items.first.menuNameSnapshot, 'Es Kopi Susu Gula Aren');
      expect(mockApiOrder.items.first.unitPriceSnapshot, 22000);

      final laravelOrder = OrderModel.fromJson(<String, dynamic>{
        'id': 55,
        'pickup_code': 'KK-001',
        'pickup_date': '2026-11-24',
        'status': 'DIPROSES',
        'total_amount': 44000,
        'customer_note': '',
        'created_at': '2026-11-24T01:30:00Z',
        'outlet': <String, dynamic>{
          'id': 2,
          'code': 'OUT-02',
          'name': 'KopiKita Kuningan Tower',
          'location_detail': 'Lt. 2 Food Promenade',
        },
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 10,
            'menu_id': 1,
            'menu_name': 'Es Kopi Susu Gula Aren',
            'unit_price': 22000,
            'quantity': 2,
            'subtotal': 44000,
          },
        ],
      });

      expect(laravelOrder.outletId, 2);
      expect(laravelOrder.outlet.locationDetail, 'Lt. 2 Food Promenade');
      expect(laravelOrder.pickupCode, 'KK-001');
      expect(laravelOrder.status, OrderStatus.diproses);
      expect(laravelOrder.customerNote, isNull);
      expect(laravelOrder.formattedCreatedAtWib, '24 Nov 2026, 08.30 WIB');
      expect(
        laravelOrder.items.single,
        const OrderItemModel(
          id: 10,
          menuId: 1,
          menuNameSnapshot: 'Es Kopi Susu Gula Aren',
          unitPriceSnapshot: 22000,
          quantity: 2,
          subtotal: 44000,
        ),
      );
    });

    test(
        'ApiClient.createOrder sends POST /orders with Bearer token & parses HTTP 201 envelope',
        () async {
      String? capturedMethod;
      String? capturedPath;
      String? capturedAuthHeader;
      String? capturedScenarioHeader;
      Map<String, dynamic>? capturedBody;

      final mockClient = MockClient((http.Request request) async {
        capturedMethod = request.method;
        capturedPath = request.url.path;
        capturedAuthHeader = request.headers['Authorization'];
        capturedScenarioHeader = request.headers['X-Mock-Scenario'];
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;

        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'message': 'Pesanan berhasil dibuat',
            'meta': <String, dynamic>{
              'server_time': '2026-11-24T08:15:00+07:00',
            },
            'data': <String, dynamic>{
              'id': 88,
              'pickup_code': 'KK-001',
              'pickup_date': '2026-11-24',
              'status': 'MENUNGGU',
              'total_amount': 44000,
              'customer_note': 'Tanpa gula',
              'created_at': '2026-11-24T08:15:00+07:00',
              'outlet': <String, dynamic>{
                'id': 1,
                'code': 'OUT-01',
                'name': 'KopiKita Sudirman Plaza',
              },
              'items': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 12,
                  'menu_id': 1,
                  'menu_name': 'Es Kopi Susu Gula Aren',
                  'unit_price': 22000,
                  'quantity': 2,
                  'subtotal': 44000,
                },
              ],
            },
          }),
          201,
        );
      });

      final config = AppConfig(
        apiBaseUrl: 'http://localhost:8000/api/v1',
        useMockApi: false,
      );
      final apiClient = ApiClient(config: config, httpClient: mockClient);

      final response = await apiClient.createOrder(
        token: 'sanctum_token_123',
        payload: <String, dynamic>{
          'outlet_id': 1,
          'customer_note': 'Tanpa gula',
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'menu_id': 1, 'quantity': 2},
          ],
        },
      );

      expect(capturedMethod, 'POST');
      expect(capturedPath, '/api/v1/orders');
      expect(capturedAuthHeader, 'Bearer sanctum_token_123');
      expect(capturedScenarioHeader, isNull);
      expect(capturedBody?['outlet_id'], 1);
      expect(response.data.id, 88);
      expect(response.data.pickupCode, 'KK-001');
      expect(response.data.items.single.menuNameSnapshot, 'Es Kopi Susu Gula Aren');
      expect(response.data.items.single.unitPriceSnapshot, 22000);
    });

    test('CheckoutError parses business-rule errors with and without details',
        () {
      final unavailableWithDetails = CheckoutError.fromApiException(
        const ApiException(
          statusCode: 422,
          code: 'MENU_UNAVAILABLE',
          message: 'Sebagian menu habis.',
          details: <String, dynamic>{
            'unavailable_menus': <Map<String, dynamic>>[
              <String, dynamic>{'menu_id': 10, 'name': 'Butter Croissant'},
            ],
          },
        ),
      );
      expect(
        unavailableWithDetails.kind,
        CheckoutFailureKind.menuUnavailable,
      );
      expect(unavailableWithDetails.unavailableMenuIds, <int>{10});
      expect(
        unavailableWithDetails.unavailableMenuNames,
        <String>['Butter Croissant'],
      );
      expect(unavailableWithDetails.isRetryable, isFalse);

      final closedWithDetails = CheckoutError.fromApiException(
        const ApiException(
          statusCode: 422,
          code: 'OUTLET_CLOSED',
          message: 'Outlet tutup.',
          details: <String, dynamic>{
            'open_time': '07:00:00',
            'close_time': '17:00:00',
          },
        ),
      );
      expect(closedWithDetails.kind, CheckoutFailureKind.outletClosed);
      expect(closedWithDetails.operatingHoursHint, '07.00–17.00 WIB');

      final maxQty = CheckoutError.fromApiException(
        const ApiException(
          statusCode: 422,
          code: 'MAX_QUANTITY_EXCEEDED',
          message: 'Maksimal 5 porsi per menu.',
          details: <String, dynamic>{
            'violations': <Map<String, dynamic>>[
              <String, dynamic>{'menu_id': 1, 'requested_quantity': 6},
            ],
          },
        ),
      );
      expect(maxQty.kind, CheckoutFailureKind.maxQuantityExceeded);
      expect(maxQty.violatedMenuIds, <int>{1});

      final laravelActiveLimit = CheckoutError.fromApiException(
        const ApiException(
          statusCode: 422,
          code: 'ACTIVE_ORDER_LIMIT_REACHED',
          message: 'Anda masih memiliki 3 pesanan aktif.',
        ),
      );
      expect(
        laravelActiveLimit.kind,
        CheckoutFailureKind.activeOrderLimitReached,
      );

      final networkErr = CheckoutError.fromApiException(
        const ApiException(
          statusCode: 0,
          code: 'NETWORK_ERROR',
          message: 'Tidak dapat terhubung ke server.',
        ),
      );
      expect(networkErr.kind, CheckoutFailureKind.networkError);
      expect(networkErr.isRetryable, isTrue);

      final notFoundErr = CheckoutError.fromApiException(
        const ApiException(
          statusCode: 404,
          code: 'RESOURCE_NOT_FOUND',
          message: 'Outlet tidak ditemukan atau tidak aktif.',
        ),
      );
      expect(notFoundErr.kind, CheckoutFailureKind.resourceNotFound);
      expect(notFoundErr.isRetryable, isFalse);
      expect(notFoundErr.title, 'Outlet atau Menu Tidak Ditemukan');
    });

    test(
        'CartController marks unavailable/closed cleanly without dropping valid items and clamps runes safely',
        () {
      final cart = CartController();
      cart.addItem(outlet: _outlet1, menu: _menuAren);
      cart.addItem(outlet: _outlet1, menu: _menuPandan);
      expect(cart.canCheckout, isTrue);

      cart.markMenusUnavailable(<int>[_menuPandan.id]);
      expect(cart.items.length, 2);
      expect(cart.hasUnavailableItems, isTrue);
      expect(cart.unavailableItems.single.menu.id, _menuPandan.id);
      expect(cart.canCheckout, isFalse);

      cart.removeUnavailableItems();
      expect(cart.items.single.menu.id, _menuAren.id);
      expect(cart.canCheckout, isTrue);

      cart.markOutletClosed();
      expect(cart.isOutletOpen, isFalse);
      expect(cart.canCheckout, isFalse);

      // Verify missing menu sync behavior (default preserves, flag marks unavailable).
      final syncCart = CartController();
      syncCart.addItem(outlet: _outlet1, menu: _menuAren);
      syncCart.addItem(outlet: _outlet1, menu: _menuPandan);
      syncCart.syncMenusForOutlet(
        outletId: _outlet1.id,
        menus: const <MenuModel>[_menuAren],
      );
      expect(syncCart.hasUnavailableItems, isFalse);

      syncCart.syncMenusForOutlet(
        outletId: _outlet1.id,
        menus: const <MenuModel>[_menuAren],
        markMissingAsUnavailable: true,
      );
      expect(syncCart.hasUnavailableItems, isTrue);
      expect(syncCart.unavailableItems.single.menu.id, _menuPandan.id);
      syncCart.dispose();

      // Verify emoji/surrogate pairs are never split at code-unit boundary 200.
      final emojiNote = '${List<String>.filled(199, 'a').join()}☕';
      final overflowNote = '${emojiNote}b';
      cart.setCustomerNote(overflowNote);
      expect(cart.customerNote.runes.length, 200);
      expect(cart.customerNote.endsWith('☕'), isTrue);

      cart.dispose();
    });

    test(
        'ApiClient._mockCreateOrder enforces BR-03..BR-07 and generates unique 6-char safe pickup codes',
        () async {
      final config = AppConfig(useMockApi: true);
      final apiClient = ApiClient(config: config);
      final loginResp = await apiClient.login(
        email: 'customer1@kopikita.test',
        password: 'password',
      );
      final token = loginResp.data.token;

      // BR-03 duplicate menu_id aggregation > 5 must be rejected.
      await expectLater(
        apiClient.createOrder(
          token: token,
          payload: <String, dynamic>{
            'outlet_id': 1,
            'items': <Map<String, dynamic>>[
              <String, dynamic>{'menu_id': 1, 'quantity': 3},
              <String, dynamic>{'menu_id': 1, 'quantity': 3},
            ],
          },
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'MAX_QUANTITY_EXCEEDED'),
        ),
      );

      // BR-04 sold-out MN-10 at OUT-01 must be rejected with details.
      await expectLater(
        apiClient.createOrder(
          token: token,
          payload: <String, dynamic>{
            'outlet_id': 1,
            'items': <Map<String, dynamic>>[
              <String, dynamic>{'menu_id': 10, 'quantity': 1},
            ],
          },
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'MENU_UNAVAILABLE'),
        ),
      );

      // BR-07 closed outlet must be rejected.
      apiClient.setMockOutletOpen(1, false);
      await expectLater(
        apiClient.createOrder(
          token: token,
          payload: <String, dynamic>{
            'outlet_id': 1,
            'items': <Map<String, dynamic>>[
              <String, dynamic>{'menu_id': 1, 'quantity': 1},
            ],
          },
        ),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'OUTLET_CLOSED'),
        ),
      );

      // BR-05 & BR-06 valid checkout creates snapshot & safe 6-char code.
      apiClient.setMockOutletOpen(1, true);
      final orderResp = await apiClient.createOrder(
        token: token,
        payload: <String, dynamic>{
          'outlet_id': 1,
          'customer_note': 'Es sedikit',
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'menu_id': 1, 'quantity': 2},
            <String, dynamic>{'menu_id': 2, 'quantity': 1},
          ],
        },
      );
      final order = orderResp.data;
      expect(order.status, OrderStatus.menunggu);
      expect(order.totalAmount, 22000 * 2 + 24000);
      expect(order.customerNote, 'Es sedikit');
      expect(order.pickupCode.length, 6);
      expect(
        RegExp(r'^[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{6}$')
            .hasMatch(order.pickupCode),
        isTrue,
      );
    });

    test(
        'OrderStatus.fromApi maps unknown or null values safely without enabling cancel',
        () {
      expect(OrderStatus.fromApi('MENUNGGU'), OrderStatus.menunggu);
      expect(OrderStatus.fromApi('menunggu').canCustomerCancel, isTrue);
      expect(OrderStatus.fromApi('diproses'), OrderStatus.diproses);
      expect(OrderStatus.fromApi('SIAP_DIAMBIL'), OrderStatus.siapDiambil);
      expect(OrderStatus.fromApi('SELESAI'), OrderStatus.selesai);
      expect(OrderStatus.fromApi('DIBATALKAN'), OrderStatus.dibatalkan);

      final unknownStatus = OrderStatus.fromApi('EXPIRED_CUSTOM');
      expect(unknownStatus, OrderStatus.unknown);
      expect(unknownStatus.canCustomerCancel, isFalse);
      expect(unknownStatus.isActive, isFalse);
      expect(unknownStatus.isTerminal, isFalse);

      final nullStatus = OrderStatus.fromApi(null);
      expect(nullStatus, OrderStatus.unknown);
      expect(nullStatus.canCustomerCancel, isFalse);
      expect(nullStatus.isActive, isFalse);
    });

    test(
        'ApiException.fromResponseMap hides raw SQL details on unhandled HTTP 500 responses',
        () {
      final exception = ApiException.fromResponseMap(
        statusCode: 500,
        body: <String, dynamic>{
          'message':
              "SQLSTATE[23000]: Integrity constraint violation: 1062 Duplicate entry '2026-11-25-KK-001'",
        },
      );

      expect(exception.statusCode, 500);
      expect(exception.code, 'HTTP_500');
      expect(exception.message, isNot(contains('SQLSTATE')));
      expect(exception.message, contains('HTTP 500'));
    });

    test(
        'ApiClient.getOrders sends scope & group params and OrderController filters/sorts active orders',
        () async {
      Uri? capturedUri;
      String? capturedAuthHeader;

      final mockClient = MockClient((http.Request request) async {
        capturedUri = request.url;
        capturedAuthHeader = request.headers['Authorization'];
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'message': 'Daftar pesanan dimuat',
            'meta': <String, dynamic>{
              'server_time': '2026-11-25T10:15:00+07:00',
            },
            'data': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 10,
                'pickup_code': 'OLD111',
                'pickup_date': '2026-11-25',
                'status': 'MENUNGGU',
                'total_amount': 22000,
                'created_at': '2026-11-25T08:00:00+07:00',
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
                    'quantity': 1,
                    'subtotal': 22000,
                  },
                ],
              },
              <String, dynamic>{
                'id': 11,
                'pickup_code': 'DONE99',
                'pickup_date': '2026-11-25',
                'status': 'SELESAI',
                'total_amount': 24000,
                'created_at': '2026-11-25T09:00:00+07:00',
                'outlet': <String, dynamic>{
                  'id': 1,
                  'code': 'OUT-01',
                  'name': 'KopiKita Sudirman Plaza',
                },
                'items': <Map<String, dynamic>>[],
              },
              <String, dynamic>{
                'id': 12,
                'pickup_code': 'NEW222',
                'pickup_date': '2026-11-25',
                'status': 'SIAP_DIAMBIL',
                'total_amount': 25000,
                'created_at': '2026-11-25T10:00:00+07:00',
                'outlet': <String, dynamic>{
                  'id': 2,
                  'code': 'OUT-02',
                  'name': 'KopiKita Kuningan Tower',
                },
                'items': <Map<String, dynamic>>[],
              },
              <String, dynamic>{
                'id': 13,
                'pickup_code': 'CAN333',
                'pickup_date': '2026-11-25',
                'status': 'DIBATALKAN',
                'total_amount': 18000,
                'created_at': '2026-11-25T10:05:00+07:00',
                'outlet': <String, dynamic>{
                  'id': 1,
                  'code': 'OUT-01',
                  'name': 'KopiKita Sudirman Plaza',
                },
                'items': <Map<String, dynamic>>[],
              },
            ],
          }),
          200,
        );
      });

      final apiClient = ApiClient(
        config: AppConfig(
          apiBaseUrl: 'http://localhost:8000/api/v1',
          useMockApi: false,
        ),
        httpClient: mockClient,
      );
      final orderController = OrderController(
        repository: OrderRepository(apiClient: apiClient),
        tokenProvider: () => 'token_orders_test',
        onUnauthorized: ([_]) async {},
      );

      await orderController.loadActiveOrders();

      expect(capturedUri?.path, '/api/v1/orders');
      expect(
        capturedUri?.queryParameters,
        <String, String>{'scope': 'active', 'group': 'active'},
      );
      expect(capturedAuthHeader, 'Bearer token_orders_test');
      expect(
        orderController.activeOrders.map((o) => o.id).toList(),
        <int>[12, 10],
      );
      expect(orderController.latestActiveOrder?.pickupCode, 'NEW222');

      orderController.dispose();
    });
  });

  group('MOB-04 Widget tests — Checkout flow, business errors & 6-char ticket',
      () {
    testWidgets(
        'successful checkout clears cart, displays dark 6-char ticket, copies code, and shows shortcut card on home',
        (WidgetTester tester) async {
      String? copiedClipboardText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall methodCall) async {
          if (methodCall.method == 'Clipboard.setData') {
            final args = methodCall.arguments as Map<dynamic, dynamic>;
            copiedClipboardText = args['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      final harness = await _createAuthenticatedHarness();

      await tester.pumpWidget(
        KopiKitaApp(
          authController: harness.authController,
          catalogController: harness.catalogController,
          cartController: harness.cartController,
          orderController: harness.orderController,
        ),
      );
      await tester.pumpAndSettle();

      // Open OUT-01 and add 2 menus (2x MN-01 + 1x MN-02 = Rp 68.000).
      await tester.tap(find.byKey(const Key('outlet_card_1')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('menu_add_button_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu_stepper_increment_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu_add_button_2')));
      await tester.pumpAndSettle();

      // Open CartScreen and enter customer note.
      await tester.tap(find.byKey(const Key('floating_cart_bar')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('cart_customer_note_field')),
      );
      await tester.enterText(
        find.byKey(const Key('cart_customer_note_field')),
        'Es sedikit saja',
      );
      await tester.pumpAndSettle();

      // Submit checkout.
      await tester.tap(find.byKey(const Key('cart_checkout_button')));
      await tester.pumpAndSettle();

      // Cart is cleared and OrderTicketScreen is open.
      expect(harness.cartController.isEmpty, isTrue);
      expect(harness.orderController.latestOrder, isNotNull);
      expect(find.byKey(const Key('order_ticket_screen')), findsOneWidget);
      expect(
        find.byKey(const Key('order_created_success_banner')),
        findsOneWidget,
      );

      // Verify DESIGN.md §6.2 dark pickup ticket card & 32px JetBrains Mono code.
      final ticketContainer = tester.widget<Container>(
        find.byKey(const Key('pickup_ticket_card')),
      );
      final ticketDecoration = ticketContainer.decoration! as BoxDecoration;
      expect(ticketDecoration.color, KopiKitaColors.ticketBg);

      final codeWidget = tester.widget<Text>(
        find.byKey(const Key('order_ticket_pickup_code')),
      );
      final expectedCode = harness.orderController.latestOrder!.pickupCode;
      expect(codeWidget.data, expectedCode);
      expect(expectedCode.length, 6);
      expect(codeWidget.style?.fontSize, 32);
      expect(codeWidget.style?.color, KopiKitaColors.linen);

      expect(
        find.byKey(const Key('order_status_badge_MENUNGGU')),
        findsOneWidget,
      );
      expect(find.text('Es Kopi Susu Gula Aren'), findsOneWidget);
      expect(find.text('Kopi Susu Pandan'), findsOneWidget);
      expect(
        find.byKey(const Key('order_ticket_customer_note')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('order_ticket_total_amount')))
            .data,
        'Rp 68.000',
      );

      // Copy code button copies pickup code to clipboard.
      await tester.tap(
        find.byKey(const Key('order_ticket_copy_code_button')),
      );
      await tester.pumpAndSettle();
      expect(copiedClipboardText, expectedCode);
      expect(
        find.text('Kode pengambilan $expectedCode disalin.'),
        findsOneWidget,
      );

      // Return to catalog and back to OutletSelectionScreen to verify shortcut card.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('order_ticket_back_to_catalog_button')),
      );
      await tester.tap(
        find.byKey(const Key('order_ticket_back_to_catalog_button')),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Kembali ke daftar outlet'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('nav_status_badge')), findsOneWidget);
      await tester.tap(find.byKey(const Key('nav_tab_status')));
      await tester.pumpAndSettle();
      final createdOrderId = harness.orderController.latestOrder!.id;
      expect(
        find.byKey(Key('order_history_card_$createdOrderId')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(Key('order_history_card_$createdOrderId')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('order_ticket_screen')), findsOneWidget);

      harness.dispose();
    });

    testWidgets(
        'OUTLET_CLOSED rejection preserves cart items and disables checkout with closed banner (BR-07)',
        (WidgetTester tester) async {
      final harness = await _createAuthenticatedHarness();

      await tester.pumpWidget(
        KopiKitaApp(
          authController: harness.authController,
          catalogController: harness.catalogController,
          cartController: harness.cartController,
          orderController: harness.orderController,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('outlet_card_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu_add_button_1')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('floating_cart_bar')));
      await tester.pumpAndSettle();

      // Simulate outlet closing just before pressing checkout.
      harness.apiClient.setMockOutletOpen(1, false);

      await tester.tap(find.byKey(const Key('cart_checkout_button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('cart_checkout_error_banner')),
        findsOneWidget,
      );
      expect(find.text('Outlet Sedang Tutup'), findsOneWidget);
      expect(
        find.byKey(const Key('cart_outlet_closed_banner')),
        findsOneWidget,
      );

      final checkoutBtn = tester.widget<FilledButton>(
        find.byKey(const Key('cart_checkout_button')),
      );
      expect(checkoutBtn.onPressed, isNull);
      expect(harness.cartController.totalItemCount, 1);

      harness.dispose();
    });

    testWidgets(
        'MENU_UNAVAILABLE rejection marks sold-out item, preserves valid items, and succeeds after removal (BR-04)',
        (WidgetTester tester) async {
      final harness = await _createAuthenticatedHarness();

      await tester.pumpWidget(
        KopiKitaApp(
          authController: harness.authController,
          catalogController: harness.catalogController,
          cartController: harness.cartController,
          orderController: harness.orderController,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('outlet_card_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu_add_button_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu_add_button_2')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('floating_cart_bar')));
      await tester.pumpAndSettle();

      // Mark menu 2 (Kopi Susu Pandan) sold out mid-session.
      harness.apiClient.setMockMenuAvailability(
        outletId: 1,
        menuId: 2,
        isAvailable: false,
      );

      await tester.tap(find.byKey(const Key('cart_checkout_button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('cart_checkout_error_banner')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('cart_remove_unavailable_button')),
        findsOneWidget,
      );
      expect(harness.cartController.items.length, 2);
      expect(harness.cartController.unavailableItems.single.menu.id, 2);

      // Remove only unavailable item; valid menu 1 remains and checkout succeeds.
      await tester.ensureVisible(
        find.byKey(const Key('cart_remove_unavailable_button')),
      );
      await tester.tap(
        find.byKey(const Key('cart_remove_unavailable_button')),
      );
      await tester.pumpAndSettle();

      expect(harness.cartController.items.single.menu.id, 1);
      expect(harness.cartController.canCheckout, isTrue);

      await tester.tap(find.byKey(const Key('cart_checkout_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('order_ticket_screen')), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('order_ticket_total_amount')))
            .data,
        'Rp 22.000',
      );

      harness.dispose();
    });

    testWidgets(
        'MENU_UNAVAILABLE without details (Laravel OrderService shape) syncs fresh catalog and marks sold-out item',
        (WidgetTester tester) async {
      var menuFetchCount = 0;
      final mockHttpClient = MockClient((http.Request request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/auth/login')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Login berhasil',
              'meta': <String, dynamic>{
                'server_time': '2026-11-24T08:00:00+07:00',
              },
              'data': <String, dynamic>{
                'token': 'laravel_test_token',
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
                'server_time': '2026-11-24T08:00:00+07:00',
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
                'server_time': '2026-11-24T08:00:00+07:00',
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
        if (request.method == 'GET' && path.endsWith('/outlets/1/menus')) {
          menuFetchCount++;
          final menu2Available = menuFetchCount == 1;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'OK',
              'meta': <String, dynamic>{
                'server_time': '2026-11-24T08:05:00+07:00',
              },
              'data': <String, dynamic>{
                'outlet': <String, dynamic>{
                  'id': 1,
                  'code': 'OUT-01',
                  'name': 'KopiKita Sudirman Plaza',
                  'is_open_now': true,
                },
                'menus': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id': 1,
                    'code': 'MN-01',
                    'name': 'Es Kopi Susu Gula Aren',
                    'description': 'Espresso & gula aren',
                    'base_price': 22000,
                    'image_url': null,
                    'is_available': true,
                    'category': <String, dynamic>{
                      'id': 1,
                      'slug': 'kopi-susu',
                      'name': 'Kopi Susu',
                      'icon': 'coffee',
                    },
                  },
                  <String, dynamic>{
                    'id': 2,
                    'code': 'MN-02',
                    'name': 'Kopi Susu Pandan',
                    'description': 'Kopi susu pandan',
                    'base_price': 24000,
                    'image_url': null,
                    'is_available': menu2Available,
                    'category': <String, dynamic>{
                      'id': 1,
                      'slug': 'kopi-susu',
                      'name': 'Kopi Susu',
                      'icon': 'coffee',
                    },
                  },
                ],
              },
            }),
            200,
          );
        }
        if (request.method == 'POST' && path.endsWith('/orders')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': false,
              'error': <String, dynamic>{
                'code': 'MENU_UNAVAILABLE',
                'message':
                    "Menu 'Kopi Susu Pandan' sedang habis di KopiKita Sudirman Plaza.",
              },
            }),
            422,
          );
        }
        return http.Response('Not found', 404);
      });

      final harness = await _createAuthenticatedHarness(
        useMockApi: false,
        httpClient: mockHttpClient,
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

      await tester.tap(find.byKey(const Key('outlet_card_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu_add_button_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu_add_button_2')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('floating_cart_bar')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('cart_checkout_button')));
      await tester.pumpAndSettle();

      expect(menuFetchCount, greaterThanOrEqualTo(2));
      expect(
        find.byKey(const Key('cart_checkout_error_banner')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('cart_remove_unavailable_button')),
        findsOneWidget,
      );
      expect(harness.cartController.items.length, 2);
      expect(harness.cartController.unavailableItems.single.menu.id, 2);

      harness.dispose();
    });

    testWidgets(
        'MAX_QUANTITY_EXCEEDED scenario displays friendly banner and keeps cart intact (BR-03)',
        (WidgetTester tester) async {
      final harness = await _createAuthenticatedHarness();

      await tester.pumpWidget(
        KopiKitaApp(
          authController: harness.authController,
          catalogController: harness.catalogController,
          cartController: harness.cartController,
          orderController: harness.orderController,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('outlet_card_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu_add_button_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('floating_cart_bar')));
      await tester.pumpAndSettle();

      harness.config.mockScenario = 'MAX_QUANTITY_EXCEEDED';

      await tester.tap(find.byKey(const Key('cart_checkout_button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('cart_checkout_error_banner')),
        findsOneWidget,
      );
      expect(find.text('Batas Porsi Terlampaui'), findsOneWidget);
      expect(
        find.text('Maksimal 5 porsi per menu dalam satu pesanan.'),
        findsOneWidget,
      );
      expect(harness.cartController.totalItemCount, 1);

      harness.dispose();
    });

    testWidgets(
        'OrderTicketScreen renders cleanly at 375x812 in Light & Dark Mode and resets on logout',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final harness = await _createAuthenticatedHarness();

      await tester.pumpWidget(
        KopiKitaApp(
          authController: harness.authController,
          catalogController: harness.catalogController,
          cartController: harness.cartController,
          orderController: harness.orderController,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('outlet_card_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu_add_button_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('floating_cart_bar')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('cart_checkout_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('order_ticket_screen')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Switch to Dark Mode on OrderTicketScreen and confirm zero overflow.
      harness.authController.setThemeMode(ThemeMode.dark);
      await tester.pumpAndSettle();
      expect(harness.authController.themeMode, ThemeMode.dark);
      expect(tester.takeException(), isNull);

      // Navigate back to MainShellScreen, check Status badge, and log out via Pengaturan tab.
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Kembali ke daftar outlet'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('nav_status_badge')), findsOneWidget);
      await tester.tap(find.byKey(const Key('nav_tab_settings')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('logout_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('logout_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('logout_confirm_button')));
      await tester.pumpAndSettle();

      expect(harness.orderController.latestOrder, isNull);
      expect(harness.orderController.sessionOrders, isEmpty);
      expect(find.text('Masuk ke Akun Pelanggan'), findsOneWidget);

      harness.dispose();
    });

    testWidgets(
        'Laravel OutletResource (is_active) keeps CartScreen closed after OUTLET_CLOSED refresh and detects soft-deleted menu',
        (WidgetTester tester) async {
      var outletClosedOnServer = false;
      var softDeleteMenu2 = false;

      final mockHttpClient = MockClient((http.Request request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/auth/login')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Login berhasil',
              'meta': <String, dynamic>{
                'server_time': '2026-11-24T16:59:00+07:00',
              },
              'data': <String, dynamic>{
                'token': 'laravel_test_token',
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
                'server_time': '2026-11-24T17:00:05+07:00',
              },
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 1,
                  'code': 'OUT-01',
                  'name': 'KopiKita Sudirman Plaza',
                  'location_detail': 'Lobby Utara',
                  'open_time': '07:00:00',
                  'close_time': '17:00:00',
                  'is_active': !outletClosedOnServer,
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
                'server_time': '2026-11-24T16:59:00+07:00',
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
        if (request.method == 'GET' && path.endsWith('/outlets/1/menus')) {
          final menus = <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 1,
              'code': 'MN-01',
              'name': 'Es Kopi Susu Gula Aren',
              'description': 'Espresso & gula aren',
              'base_price': 22000,
              'image_url': null,
              'is_available': true,
              'category': <String, dynamic>{
                'id': 1,
                'slug': 'kopi-susu',
                'name': 'Kopi Susu',
                'icon': 'coffee',
              },
            },
            if (!softDeleteMenu2)
              <String, dynamic>{
                'id': 2,
                'code': 'MN-02',
                'name': 'Kopi Susu Pandan',
                'description': 'Kopi susu pandan',
                'base_price': 24000,
                'image_url': null,
                'is_available': true,
                'category': <String, dynamic>{
                  'id': 1,
                  'slug': 'kopi-susu',
                  'name': 'Kopi Susu',
                  'icon': 'coffee',
                },
              },
          ];
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'OK',
              'meta': <String, dynamic>{
                'server_time': '2026-11-24T17:00:05+07:00',
              },
              'data': <String, dynamic>{
                'outlet': <String, dynamic>{
                  'id': 1,
                  'code': 'OUT-01',
                  'name': 'KopiKita Sudirman Plaza',
                  'location_detail': 'Lobby Utara',
                  'open_time': '07:00:00',
                  'close_time': '17:00:00',
                  'is_active': !outletClosedOnServer,
                },
                'menus': menus,
              },
            }),
            200,
          );
        }
        if (request.method == 'POST' && path.endsWith('/orders')) {
          if (softDeleteMenu2) {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': false,
                'error': <String, dynamic>{
                  'code': 'MENU_UNAVAILABLE',
                  'message': 'Menu dengan ID #2 tidak tersedia.',
                },
              }),
              422,
            );
          }
          if (outletClosedOnServer) {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': false,
                'error': <String, dynamic>{
                  'code': 'OUTLET_CLOSED',
                  'message':
                      'Outlet KopiKita Sudirman Plaza sedang tutup. Jam operasional: 07:00:00 - 17:00:00 WIB.',
                },
              }),
              422,
            );
          }
        }
        return http.Response('Not found', 404);
      });

      final harness = await _createAuthenticatedHarness(
        useMockApi: false,
        httpClient: mockHttpClient,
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

      await tester.tap(find.byKey(const Key('outlet_card_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu_add_button_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu_add_button_2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('floating_cart_bar')));
      await tester.pumpAndSettle();

      // 1) Simulate Laravel soft-deleting / deactivating menu 2 before checkout.
      softDeleteMenu2 = true;
      await tester.tap(find.byKey(const Key('cart_checkout_button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('cart_checkout_error_banner')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('cart_remove_unavailable_button')),
        findsOneWidget,
      );
      expect(harness.cartController.unavailableItems.single.menu.id, 2);

      // Remove unavailable menu 2 while valid menu 1 stays in cart.
      await tester.ensureVisible(
        find.byKey(const Key('cart_remove_unavailable_button')),
      );
      await tester.tap(
        find.byKey(const Key('cart_remove_unavailable_button')),
      );
      await tester.pumpAndSettle();
      expect(harness.cartController.items.single.menu.id, 1);

      // 2) Simulate outlet closing at 17:00:05 WIB on Laravel (is_active: false).
      softDeleteMenu2 = false;
      outletClosedOnServer = true;
      await tester.tap(find.byKey(const Key('cart_checkout_button')));
      await tester.pumpAndSettle();

      expect(harness.cartController.isOutletOpen, isFalse);
      expect(
        find.byKey(const Key('cart_outlet_closed_banner')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('cart_checkout_button')))
            .onPressed,
        isNull,
      );
      expect(harness.cartController.items.single.menu.id, 1);

      harness.dispose();
    });

    testWidgets(
        'displays and opens all 3 active orders on OutletSelectionScreen, enforces 3-order cap, and updates on SELESAI',
        (WidgetTester tester) async {
      final harness = await _createAuthenticatedHarness();

      await tester.pumpWidget(
        KopiKitaApp(
          authController: harness.authController,
          catalogController: harness.catalogController,
          cartController: harness.cartController,
          orderController: harness.orderController,
        ),
      );
      await tester.pumpAndSettle();

      Future<void> placeOrderAtOutlet({
        required int outletId,
        required int menuId,
      }) async {
        await tester.ensureVisible(find.byKey(Key('outlet_card_$outletId')));
        await tester.tap(find.byKey(Key('outlet_card_$outletId')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(Key('menu_add_button_$menuId')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('floating_cart_bar')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('cart_checkout_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('order_ticket_screen')), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const Key('order_ticket_back_to_catalog_button')),
        );
        await tester.tap(
          find.byKey(const Key('order_ticket_back_to_catalog_button')),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Kembali ke daftar outlet'));
        await tester.pumpAndSettle();
      }

      // Create 3 active orders (2 at OUT-01, 1 at OUT-02).
      await placeOrderAtOutlet(outletId: 1, menuId: 1);
      await placeOrderAtOutlet(outletId: 1, menuId: 2);
      await placeOrderAtOutlet(outletId: 2, menuId: 1);

      final activeOrders = harness.orderController.activeOrders;
      expect(activeOrders, hasLength(3));
      expect(find.byKey(const Key('nav_status_badge')), findsOneWidget);
      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(const Key('nav_status_badge')),
                matching: find.byType(Text),
              ),
            )
            .data,
        '3',
      );

      // Open Status tab to inspect and open all 3 active orders.
      await tester.tap(find.byKey(const Key('nav_tab_status')));
      await tester.pumpAndSettle();
      expect(find.text('Aktif (3)'), findsOneWidget);

      for (var i = 0; i < activeOrders.length; i++) {
        final order = activeOrders[i];
        final cardFinder = find.byKey(Key('order_history_card_${order.id}'));
        await tester.ensureVisible(cardFinder);
        await tester.pumpAndSettle();
        expect(cardFinder, findsOneWidget);
        await tester.tap(cardFinder);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('order_ticket_screen')), findsOneWidget);
        expect(
          tester
              .widget<Text>(find.byKey(const Key('order_ticket_pickup_code')))
              .data,
          order.pickupCode,
        );
        expect(find.text('Kembali ke Daftar Pesanan'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('order_ticket_back_to_catalog_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('order_ticket_back_to_catalog_button')),
        );
        await tester.pumpAndSettle();
      }

      // Return to Outlet & Menu tab: 4th active order checkout is rejected with ACTIVE_ORDER_LIMIT_REACHED.
      await tester.tap(find.byKey(const Key('nav_tab_outlets')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('outlet_card_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('outlet_card_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu_add_button_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('floating_cart_bar')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cart_checkout_button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('cart_checkout_error_banner')),
        findsOneWidget,
      );
      expect(find.text('Batas Pesanan Aktif Tercapai'), findsOneWidget);
      expect(harness.cartController.totalItemCount, 1);

      // Return to MainShellScreen, open Status tab, mark oldest order SELESAI, and refresh.
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Kembali ke daftar outlet'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('nav_tab_status')));
      await tester.pumpAndSettle();

      final completedOrder = activeOrders.last;
      harness.apiClient.setMockOrderStatus(
        completedOrder.id,
        OrderStatus.selesai,
      );

      await tester.tap(find.byKey(const Key('order_history_refresh_button')));
      await tester.pumpAndSettle();

      expect(harness.orderController.activeOrders, hasLength(2));
      expect(
        find.byKey(Key('order_history_card_${completedOrder.id}')),
        findsNothing,
      );
      expect(find.text('Aktif (2)'), findsOneWidget);
      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(const Key('nav_status_badge')),
                matching: find.byType(Text),
              ),
            )
            .data,
        '2',
      );

      harness.dispose();
    });

    testWidgets(
        'restores all 3 active orders from GET /orders on startup at 375x812 Light & Dark Mode',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final mockHttpClient = MockClient((http.Request request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/auth/login')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Login berhasil',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T10:00:00+07:00',
              },
              'data': <String, dynamic>{
                'token': 'restart_test_token',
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
        if (request.method == 'GET' && path.endsWith('/orders')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'OK',
              'meta': <String, dynamic>{
                'server_time': '2026-11-25T10:00:00+07:00',
              },
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 301,
                  'pickup_code': 'AAA222',
                  'pickup_date': '2026-11-25',
                  'status': 'MENUNGGU',
                  'total_amount': 22000,
                  'created_at': '2026-11-25T09:00:00+07:00',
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
                      'quantity': 1,
                      'subtotal': 22000,
                    },
                  ],
                },
                <String, dynamic>{
                  'id': 302,
                  'pickup_code': 'BBB333',
                  'pickup_date': '2026-11-25',
                  'status': 'DIPROSES',
                  'total_amount': 24000,
                  'created_at': '2026-11-25T09:15:00+07:00',
                  'outlet': <String, dynamic>{
                    'id': 2,
                    'code': 'OUT-02',
                    'name': 'KopiKita Kuningan Tower',
                  },
                  'items': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'menu_id': 2,
                      'menu_name': 'Kopi Susu Pandan',
                      'unit_price': 24000,
                      'quantity': 1,
                      'subtotal': 24000,
                    },
                  ],
                },
                <String, dynamic>{
                  'id': 303,
                  'pickup_code': 'CCC444',
                  'pickup_date': '2026-11-25',
                  'status': 'SIAP_DIAMBIL',
                  'total_amount': 28000,
                  'created_at': '2026-11-25T09:30:00+07:00',
                  'outlet': <String, dynamic>{
                    'id': 3,
                    'code': 'OUT-03',
                    'name': 'KopiKita SCBD Hub',
                  },
                  'items': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'menu_id': 12,
                      'menu_name': 'Smoked Beef & Cheese Sandwich',
                      'unit_price': 28000,
                      'quantity': 1,
                      'subtotal': 28000,
                    },
                  ],
                },
                <String, dynamic>{
                  'id': 304,
                  'pickup_code': 'DDD555',
                  'pickup_date': '2026-11-25',
                  'status': 'SELESAI',
                  'total_amount': 20000,
                  'created_at': '2026-11-25T08:00:00+07:00',
                  'outlet': <String, dynamic>{
                    'id': 1,
                    'code': 'OUT-01',
                    'name': 'KopiKita Sudirman Plaza',
                  },
                  'items': const <Map<String, dynamic>>[],
                },
              ],
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final harness = await _createAuthenticatedHarness(
        useMockApi: false,
        httpClient: mockHttpClient,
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

      expect(find.byKey(const Key('nav_status_badge')), findsOneWidget);
      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(const Key('nav_status_badge')),
                matching: find.byType(Text),
              ),
            )
            .data,
        '3',
      );
      await tester.tap(find.byKey(const Key('nav_tab_status')));
      await tester.pumpAndSettle();
      expect(find.text('Aktif (3)'), findsOneWidget);
      expect(find.byKey(const Key('order_history_card_301')), findsOneWidget);
      expect(find.byKey(const Key('order_history_card_302')), findsOneWidget);
      expect(find.byKey(const Key('order_history_card_303')), findsOneWidget);
      expect(find.byKey(const Key('order_history_card_304')), findsNothing);
      expect(tester.takeException(), isNull);

      // Verify Dark Mode renders cleanly without overflow via Pengaturan tab.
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

      harness.dispose();
    });

    testWidgets(
        'OUTLET_CLOSED scenario keeps cart closed even when GET /outlets returns open, and editing customer_note clears error banner',
        (WidgetTester tester) async {
      final harness = await _createAuthenticatedHarness();

      await tester.pumpWidget(
        KopiKitaApp(
          authController: harness.authController,
          catalogController: harness.catalogController,
          cartController: harness.cartController,
          orderController: harness.orderController,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('outlet_card_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu_add_button_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('floating_cart_bar')));
      await tester.pumpAndSettle();

      // Scenario triggers OUTLET_CLOSED while GET /outlets still reports open.
      harness.config.mockScenario = 'OUTLET_CLOSED';

      await tester.tap(find.byKey(const Key('cart_checkout_button')));
      await tester.pumpAndSettle();

      expect(harness.cartController.isOutletOpen, isFalse);
      expect(
        find.byKey(const Key('cart_checkout_error_banner')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('cart_outlet_closed_banner')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('cart_checkout_button')))
            .onPressed,
        isNull,
      );

      // Editing customer_note clears CheckoutErrorBanner cleanly.
      await tester.ensureVisible(
        find.byKey(const Key('cart_customer_note_field')),
      );
      await tester.enterText(
        find.byKey(const Key('cart_customer_note_field')),
        'Tanpa gula',
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('cart_checkout_error_banner')),
        findsNothing,
      );

      harness.dispose();
    });
  });
}
