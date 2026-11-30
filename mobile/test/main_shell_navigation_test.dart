import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mobile/core/config/app_config.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/core/theme/kopikita_theme.dart';
import 'package:mobile/core/widgets/kopikita_brand_mark.dart';
import 'package:mobile/features/account/controllers/account_controller.dart';
import 'package:mobile/features/account/data/account_repository.dart';
import 'package:mobile/features/account/screens/change_password_screen.dart';
import 'package:mobile/features/account/screens/edit_profile_screen.dart';
import 'package:mobile/features/account/screens/settings_hub_screen.dart';
import 'package:mobile/features/auth/controllers/auth_controller.dart';
import 'package:mobile/features/auth/models/user_model.dart';
import 'package:mobile/features/cart/controllers/cart_controller.dart';
import 'package:mobile/features/cart/screens/cart_screen.dart';
import 'package:mobile/features/catalog/controllers/catalog_controller.dart';
import 'package:mobile/features/catalog/data/catalog_repository.dart';
import 'package:mobile/features/catalog/screens/menu_catalog_screen.dart';
import 'package:mobile/features/navigation/screens/main_shell_screen.dart';
import 'package:mobile/features/orders/controllers/order_controller.dart';
import 'package:mobile/features/orders/data/order_repository.dart';
import 'package:mobile/features/orders/screens/order_history_screen.dart';
import 'package:mobile/features/orders/screens/order_ticket_screen.dart';
import 'package:mobile/main.dart';

class _ShellHarness {
  _ShellHarness({
    required this.authController,
    required this.catalogController,
    required this.cartController,
    required this.orderController,
    required this.accountController,
  });

  final AuthController authController;
  final CatalogController catalogController;
  final CartController cartController;
  final OrderController orderController;
  final AccountController accountController;

  void dispose() {
    accountController.dispose();
    orderController.dispose();
    cartController.dispose();
    catalogController.dispose();
    authController.dispose();
  }
}

Future<_ShellHarness> _createMockHarness() async {
  final config = AppConfig(useMockApi: true);
  final apiClient = ApiClient(
    config: config,
    nowProvider: () => DateTime(2026, 11, 30, 10, 0),
  );
  final tokenStorage = TokenStorage(useMemoryOnly: true);
  final auth = AuthController(
    config: config,
    apiClient: apiClient,
    tokenStorage: tokenStorage,
  );
  await auth.restoreSession();
  final loggedIn = await auth.login(
    email: 'customer1@kopikita.test',
    password: 'password',
  );
  expect(loggedIn, isTrue);

  final catalog = CatalogController(
    repository: CatalogRepository(apiClient: apiClient),
    tokenProvider: () => auth.token,
    onUnauthorized: auth.handleUnauthorized,
    onServerTimeUpdated: auth.updateServerTime,
  );
  final cart = CartController();
  final orders = OrderController(
    repository: OrderRepository(apiClient: apiClient),
    tokenProvider: () => auth.token,
    onUnauthorized: auth.handleUnauthorized,
    onServerTimeUpdated: auth.updateServerTime,
  );
  final account = AccountController(
    repository: AccountRepository(apiClient: apiClient),
    tokenProvider: () => auth.token,
    onUserUpdated: auth.updateCurrentUser,
    onUnauthorized: auth.handleUnauthorized,
    onServerTimeUpdated: auth.updateServerTime,
  );

  return _ShellHarness(
    authController: auth,
    catalogController: catalog,
    cartController: cart,
    orderController: orders,
    accountController: account,
  );
}

void main() {
  setUpAll(() {
    KopiKitaTypography.useRuntimeGoogleFonts = false;
  });

  group('MainShellScreen 3-tab bottom navbar & AppBar cleanup', () {
    testWidgets(
        'renders 3 tabs, clean AppBar with brand mark + single Cart icon, FloatingCartBar above navbar, and hides navbar on pushed detail screens (360x800 & 375x812, Light & Dark)',
        (WidgetTester tester) async {
      addTearDown(tester.view.reset);

      for (final viewport in const <Size>[Size(360, 800), Size(375, 812)]) {
        for (final themeMode in const <ThemeMode>[
          ThemeMode.light,
          ThemeMode.dark,
        ]) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;

          final harness = await _createMockHarness();
          harness.authController.setThemeMode(themeMode);

          await tester.pumpWidget(
            KopiKitaApp(
              authController: harness.authController,
              catalogController: harness.catalogController,
              cartController: harness.cartController,
              orderController: harness.orderController,
              accountController: harness.accountController,
            ),
          );
          await tester.pumpAndSettle();

          // Authenticated root is MainShellScreen with 3 bottom nav destinations.
          expect(find.byType(MainShellScreen), findsOneWidget);
          expect(
            find.byKey(const Key('main_bottom_navigation_bar')),
            findsOneWidget,
          );
          expect(find.byKey(const Key('nav_tab_outlets')), findsOneWidget);
          expect(find.byKey(const Key('nav_tab_status')), findsOneWidget);
          expect(find.byKey(const Key('nav_tab_settings')), findsOneWidget);

          // Tab 0 (Outlet & Menu): brand mark + single Cart icon in AppBar,
          // no receipt/sun/moon/logOut actions in AppBar, no ActiveOrdersSection.
          expect(find.byKey(const Key('home_brand_mark')), findsOneWidget);
          expect(find.byType(KopiKitaBrandMark), findsOneWidget);
          expect(
            find.byKey(const Key('outlet_screen_cart_button')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('outlet_screen_orders_button')),
            findsNothing,
          );
          expect(find.byKey(const Key('active_orders_section')), findsNothing);
          expect(
            find.descendant(
              of: find.byType(AppBar),
              matching: find.byIcon(LucideIcons.sun),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: find.byType(AppBar),
              matching: find.byIcon(LucideIcons.moon),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: find.byType(AppBar),
              matching: find.byIcon(LucideIcons.logOut),
            ),
            findsNothing,
          );
          expect(find.text('Halo, Budi Santoso'), findsOneWidget);
          expect(find.text('Pre-Order 07.00–17.00 WIB'), findsOneWidget);
          expect(find.byKey(const Key('outlet_card_1')), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Enter MenuCatalogScreen: bottom navbar must be hidden.
          await tester.tap(find.byKey(const Key('outlet_card_1')));
          await tester.pumpAndSettle();
          expect(find.byType(MenuCatalogScreen), findsOneWidget);
          expect(
            find.byKey(const Key('main_bottom_navigation_bar')),
            findsNothing,
          );

          // Add 1 item and go back to Tab 0 -> FloatingCartBar sits cleanly above NavigationBar.
          await tester.tap(find.byKey(const Key('menu_add_button_1')));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Kembali ke daftar outlet'));
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('main_bottom_navigation_bar')),
            findsOneWidget,
          );
          expect(find.byKey(const Key('floating_cart_bar')), findsOneWidget);
          final cartBarRect =
              tester.getRect(find.byKey(const Key('floating_cart_bar')));
          final navBarRect = tester.getRect(
            find.byKey(const Key('main_bottom_navigation_bar')),
          );
          expect(cartBarRect.bottom, lessThanOrEqualTo(navBarRect.top + 1));
          expect(tester.takeException(), isNull);

          // Open CartScreen: navbar hidden, no theme toggle in CartScreen AppBar.
          await tester.tap(find.byKey(const Key('floating_cart_bar')));
          await tester.pumpAndSettle();
          expect(find.byType(CartScreen), findsOneWidget);
          expect(
            find.byKey(const Key('main_bottom_navigation_bar')),
            findsNothing,
          );
          expect(
            find.descendant(
              of: find.byType(AppBar),
              matching: find.byIcon(LucideIcons.sun),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: find.byType(AppBar),
              matching: find.byIcon(LucideIcons.moon),
            ),
            findsNothing,
          );

          // Checkout -> OrderTicketScreen: navbar hidden, no theme toggle in AppBar.
          await tester.tap(find.byKey(const Key('cart_checkout_button')));
          await tester.pumpAndSettle();
          expect(find.byType(OrderTicketScreen), findsOneWidget);
          expect(
            find.byKey(const Key('main_bottom_navigation_bar')),
            findsNothing,
          );
          expect(
            find.descendant(
              of: find.byType(AppBar),
              matching: find.byIcon(LucideIcons.sun),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: find.byType(AppBar),
              matching: find.byIcon(LucideIcons.moon),
            ),
            findsNothing,
          );

          await tester.ensureVisible(
            find.byKey(const Key('order_ticket_back_to_catalog_button')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const Key('order_ticket_back_to_catalog_button')),
          );
          await tester.pumpAndSettle();

          // Back on Tab 0: Status tab badge now shows active count '1'.
          expect(
            find.byKey(const Key('main_bottom_navigation_bar')),
            findsOneWidget,
          );
          expect(find.byKey(const Key('nav_status_badge')), findsOneWidget);

          // Switch to Tab 1 (Status): embedded OrderHistoryScreen with no back arrow or theme icon.
          await tester.tap(find.byKey(const Key('nav_tab_status')));
          await tester.pumpAndSettle();
          expect(find.byType(OrderHistoryScreen), findsOneWidget);
          expect(find.text('Status Pesanan'), findsOneWidget);
          expect(
            find.descendant(
              of: find.byType(OrderHistoryScreen),
              matching: find.byIcon(LucideIcons.arrowLeft),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: find.byType(OrderHistoryScreen),
              matching: find.byIcon(LucideIcons.sun),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: find.byType(OrderHistoryScreen),
              matching: find.byIcon(LucideIcons.moon),
            ),
            findsNothing,
          );

          // Switch to Tab 2 (Pengaturan): SettingsHubScreen with no back arrow.
          await tester.tap(find.byKey(const Key('nav_tab_settings')));
          await tester.pumpAndSettle();
          expect(find.byType(SettingsHubScreen), findsOneWidget);
          expect(
            find.descendant(
              of: find.byType(SettingsHubScreen),
              matching: find.byIcon(LucideIcons.arrowLeft),
            ),
            findsNothing,
          );

          // Pushing EditProfileScreen & ChangePasswordScreen hides bottom navbar.
          await tester.ensureVisible(
            find.byKey(const Key('settings_edit_profile_tile')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('settings_edit_profile_tile')));
          await tester.pumpAndSettle();
          expect(find.byType(EditProfileScreen), findsOneWidget);
          expect(
            find.byKey(const Key('main_bottom_navigation_bar')),
            findsNothing,
          );
          await tester.tap(find.byTooltip('Kembali'));
          await tester.pumpAndSettle();

          await tester.ensureVisible(
            find.byKey(const Key('settings_change_password_tile')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const Key('settings_change_password_tile')),
          );
          await tester.pumpAndSettle();
          expect(find.byType(ChangePasswordScreen), findsOneWidget);
          expect(
            find.byKey(const Key('main_bottom_navigation_bar')),
            findsNothing,
          );
          await tester.tap(find.byTooltip('Kembali'));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('main_bottom_navigation_bar')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
          harness.dispose();
        }
      }
    });

    testWidgets(
        'MainShellScreen polls active orders, updates Status badge live, and stops polling when empty',
        (WidgetTester tester) async {
      var activeFetches = 0;
      final mockHttp = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/auth/me')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'data': <String, dynamic>{
                'id': 1,
                'name': 'Budi Santoso',
                'email': 'customer1@kopikita.test',
                'role': 'customer',
                'phone_number': '081234567890',
              },
            }),
            200,
          );
        }
        if (path.endsWith('/outlets')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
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
        if (path.endsWith('/categories')) {
          return http.Response(
            jsonEncode(<String, dynamic>{'data': <dynamic>[]}),
            200,
          );
        }
        if (path.endsWith('/orders')) {
          final scopeQuery = request.url.queryParameters['scope'] ?? '';
          if (scopeQuery == 'history') {
            return http.Response(
              jsonEncode(<String, dynamic>{'data': <dynamic>[]}),
              200,
            );
          }
          activeFetches++;
          final List<Map<String, dynamic>> data;
          if (activeFetches == 1) {
            data = <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 901,
                'pickup_code': 'AB12CD',
                'status': 'MENUNGGU',
                'total_amount': 22000,
                'created_at': '2026-11-30T10:00:00+07:00',
                'outlet': <String, dynamic>{
                  'id': 1,
                  'code': 'OUT-01',
                  'name': 'KopiKita Sudirman Plaza',
                  'location_detail': 'Lobby Utara',
                },
                'items': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'menu_id': 1,
                    'menu_name_snapshot': 'Es Kopi Susu Gula Aren',
                    'unit_price_snapshot': 22000,
                    'quantity': 1,
                    'subtotal': 22000,
                  },
                ],
              },
            ];
          } else if (activeFetches == 2) {
            data = <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 901,
                'pickup_code': 'AB12CD',
                'status': 'DIPROSES',
                'total_amount': 22000,
                'created_at': '2026-11-30T10:00:00+07:00',
                'outlet': <String, dynamic>{
                  'id': 1,
                  'code': 'OUT-01',
                  'name': 'KopiKita Sudirman Plaza',
                  'location_detail': 'Lobby Utara',
                },
                'items': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'menu_id': 1,
                    'menu_name_snapshot': 'Es Kopi Susu Gula Aren',
                    'unit_price_snapshot': 22000,
                    'quantity': 1,
                    'subtotal': 22000,
                  },
                ],
              },
            ];
          } else {
            data = <Map<String, dynamic>>[];
          }
          return http.Response(jsonEncode(<String, dynamic>{'data': data}), 200);
        }
        return http.Response(jsonEncode(<String, dynamic>{'data': null}), 200);
      });

      final config = AppConfig(useMockApi: false);
      final apiClient = ApiClient(config: config, httpClient: mockHttp);
      final tokenStorage = TokenStorage(useMemoryOnly: true);
      final auth = AuthController(
        config: config,
        apiClient: apiClient,
        tokenStorage: tokenStorage,
      );
      await tokenStorage.saveSession(
        token: 'tok-live-poll',
        user: const UserModel(
          id: 1,
          name: 'Budi Santoso',
          email: 'customer1@kopikita.test',
          role: 'customer',
          phoneNumber: '081234567890',
        ),
      );
      await auth.restoreSession();

      final catalog = CatalogController(
        repository: CatalogRepository(apiClient: apiClient),
        tokenProvider: () => auth.token,
        onUnauthorized: auth.handleUnauthorized,
      );
      final cart = CartController();
      final orders = OrderController(
        repository: OrderRepository(apiClient: apiClient),
        tokenProvider: () => auth.token,
        onUnauthorized: auth.handleUnauthorized,
      );
      final account = AccountController(
        repository: AccountRepository(apiClient: apiClient),
        tokenProvider: () => auth.token,
        onUserUpdated: auth.updateCurrentUser,
        onUnauthorized: auth.handleUnauthorized,
        onServerTimeUpdated: auth.updateServerTime,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildKopiKitaLightTheme(),
          home: MainShellScreen(
            authController: auth,
            catalogController: catalog,
            cartController: cart,
            orderController: orders,
            accountController: account,
            activeOrdersPollingInterval: const Duration(seconds: 5),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(activeFetches, 1);
      expect(find.byKey(const Key('nav_status_badge')), findsOneWidget);
      expect(orders.activeOrders.first.status.apiValue, 'MENUNGGU');

      // After 5s poll tick, order advances to DIPROSES.
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 50));
      expect(activeFetches, 2);
      expect(orders.activeOrders.first.status.apiValue, 'DIPROSES');

      // Next 5s poll tick returns empty -> badge hides & polling stops.
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 50));
      expect(activeFetches, 3);
      expect(orders.activeOrders, isEmpty);
      expect(find.byKey(const Key('nav_status_badge')), findsNothing);

      // Wait another 10s: no more polls should fire.
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(milliseconds: 50));
      expect(activeFetches, 3);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      account.dispose();
      orders.dispose();
      cart.dispose();
      catalog.dispose();
      auth.dispose();
    });

    testWidgets(
        'MainShellScreen pauses polling on pushed routes and resumes polling on pop from Settings sub-screens and OrderTicketScreen via RouteObserver',
        (WidgetTester tester) async {
      var activeFetches = 0;
      var serverStatus = 'MENUNGGU';

      Map<String, dynamic> buildOrderJson() => <String, dynamic>{
            'id': 902,
            'pickup_code': 'RT902A',
            'status': serverStatus,
            'total_amount': 22000,
            'created_at': '2026-11-30T10:00:00+07:00',
            'outlet': <String, dynamic>{
              'id': 1,
              'code': 'OUT-01',
              'name': 'KopiKita Sudirman Plaza',
              'location_detail': 'Lobby Utara',
            },
            'items': <Map<String, dynamic>>[
              <String, dynamic>{
                'menu_id': 1,
                'menu_name_snapshot': 'Es Kopi Susu Gula Aren',
                'unit_price_snapshot': 22000,
                'quantity': 1,
                'subtotal': 22000,
              },
            ],
          };

      final mockHttp = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/auth/me')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'data': <String, dynamic>{
                'id': 1,
                'name': 'Budi Santoso',
                'email': 'customer1@kopikita.test',
                'role': 'customer',
                'phone_number': '081234567890',
              },
            }),
            200,
          );
        }
        if (path.endsWith('/outlets')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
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
        if (path.endsWith('/categories')) {
          return http.Response(
            jsonEncode(<String, dynamic>{'data': <dynamic>[]}),
            200,
          );
        }
        if (path.endsWith('/orders/902')) {
          return http.Response(
            jsonEncode(<String, dynamic>{'data': buildOrderJson()}),
            200,
          );
        }
        if (path.endsWith('/orders')) {
          final scopeQuery = request.url.queryParameters['scope'] ?? '';
          if (scopeQuery == 'history') {
            return http.Response(
              jsonEncode(<String, dynamic>{'data': <dynamic>[]}),
              200,
            );
          }
          activeFetches++;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'data': <Map<String, dynamic>>[buildOrderJson()],
            }),
            200,
          );
        }
        return http.Response(jsonEncode(<String, dynamic>{'data': null}), 200);
      });

      final config = AppConfig(useMockApi: false);
      final apiClient = ApiClient(config: config, httpClient: mockHttp);
      final tokenStorage = TokenStorage(useMemoryOnly: true);
      final auth = AuthController(
        config: config,
        apiClient: apiClient,
        tokenStorage: tokenStorage,
      );
      await tokenStorage.saveSession(
        token: 'tok-route-aware',
        user: const UserModel(
          id: 1,
          name: 'Budi Santoso',
          email: 'customer1@kopikita.test',
          role: 'customer',
          phoneNumber: '081234567890',
        ),
      );
      await auth.restoreSession();

      final catalog = CatalogController(
        repository: CatalogRepository(apiClient: apiClient),
        tokenProvider: () => auth.token,
        onUnauthorized: auth.handleUnauthorized,
      );
      final cart = CartController();
      final orders = OrderController(
        repository: OrderRepository(apiClient: apiClient),
        tokenProvider: () => auth.token,
        onUnauthorized: auth.handleUnauthorized,
      );
      final account = AccountController(
        repository: AccountRepository(apiClient: apiClient),
        tokenProvider: () => auth.token,
        onUserUpdated: auth.updateCurrentUser,
        onUnauthorized: auth.handleUnauthorized,
        onServerTimeUpdated: auth.updateServerTime,
      );

      await tester.pumpWidget(
        KopiKitaApp(
          authController: auth,
          catalogController: catalog,
          cartController: cart,
          orderController: orders,
          accountController: account,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(activeFetches, 1);

      // 1) Push EditProfileScreen from Tab 2 (Pengaturan) and stay >5s:
      // polling pauses while covered, then resumes after popping back.
      await tester.tap(find.byKey(const Key('nav_tab_settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_edit_profile_tile')));
      await tester.pumpAndSettle();
      expect(find.byType(EditProfileScreen), findsOneWidget);

      final fetchesWhileEditing = activeFetches;
      await tester.pump(const Duration(seconds: 6));
      expect(activeFetches, fetchesWhileEditing);

      serverStatus = 'DIPROSES';
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(find.byType(MainShellScreen), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 50));
      expect(activeFetches, fetchesWhileEditing + 1);
      expect(orders.activeOrders.first.status.apiValue, 'DIPROSES');

      // 2) Push OrderTicketScreen from Tab 1 (Status), leave status unchanged
      // for >5s, pop back, then advance status on server and verify polling
      // still fires automatically.
      await tester.tap(find.byKey(const Key('nav_tab_status')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('order_history_card_902')));
      await tester.pumpAndSettle();
      expect(find.byType(OrderTicketScreen), findsOneWidget);

      await tester.pump(const Duration(seconds: 6));
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      final fetchesAfterTicketPop = activeFetches;

      serverStatus = 'SIAP_DIAMBIL';
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 50));
      expect(activeFetches, greaterThan(fetchesAfterTicketPop));
      expect(orders.activeOrders.first.status.apiValue, 'SIAP_DIAMBIL');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      account.dispose();
      orders.dispose();
      cart.dispose();
      catalog.dispose();
      auth.dispose();
    });
  });
}
