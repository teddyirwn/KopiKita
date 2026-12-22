import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:mobile/core/config/app_config.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/core/theme/kopikita_theme.dart';
import 'package:mobile/core/utils/rupiah_formatter.dart';
import 'package:mobile/features/auth/controllers/auth_controller.dart';
import 'package:mobile/features/cart/controllers/cart_controller.dart';
import 'package:mobile/features/catalog/controllers/catalog_controller.dart';
import 'package:mobile/features/catalog/data/catalog_repository.dart';
import 'package:mobile/features/catalog/models/category_model.dart';
import 'package:mobile/features/catalog/models/menu_model.dart';
import 'package:mobile/features/catalog/models/outlet_model.dart';
import 'package:mobile/features/catalog/utils/category_icon_resolver.dart';
import 'package:mobile/features/catalog/widgets/menu_item_card.dart';
import 'package:mobile/main.dart';

class _TestAppHarness {
  _TestAppHarness({
    required this.authController,
    required this.catalogController,
  });

  final AuthController authController;
  final CatalogController catalogController;

  void dispose() {
    catalogController.dispose();
    authController.dispose();
  }
}

Future<_TestAppHarness> _createAuthenticatedHarness({
  Map<int, bool>? mockOutletOpenOverrides,
  Set<String>? mockUnavailableKeys,
}) async {
  final config = AppConfig(useMockApi: true);
  final apiClient = ApiClient(
    config: config,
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

  return _TestAppHarness(
    authController: authController,
    catalogController: catalogController,
  );
}

void main() {
  setUpAll(() {
    KopiKitaTypography.useRuntimeGoogleFonts = false;
  });

  group('MOB-02 unit utilities and models', () {
    test('RupiahFormatter formats IDR amounts deterministically', () {
      expect(RupiahFormatter.format(0), 'Rp 0');
      expect(RupiahFormatter.format(22000), 'Rp 22.000');
      expect(RupiahFormatter.format(1250000), 'Rp 1.250.000');
      expect(RupiahFormatter.format(-5000), '-Rp 5.000');
    });

    test('AppConfig.resolveMediaUrl resolves full, relative, and null URLs',
        () {
      final config = AppConfig(apiBaseUrl: 'http://localhost:4010/api/v1');

      expect(config.resolveMediaUrl(null), isNull);
      expect(config.resolveMediaUrl('   '), isNull);
      expect(
        config.resolveMediaUrl('https://cdn.kopikita.test/menus/mn-01.jpg'),
        'https://cdn.kopikita.test/menus/mn-01.jpg',
      );
      expect(
        config.resolveMediaUrl('https://placehold.co/400x300?text=Kopi'),
        'https://placehold.co/400x300/png?text=Kopi',
      );
      expect(
        config.resolveMediaUrl('https://placehold.co/400x300/png?text=Kopi'),
        'https://placehold.co/400x300/png?text=Kopi',
      );
      expect(
        config.resolveMediaUrl('https://placehold.co/400x300/svg?text=Kopi'),
        'https://placehold.co/400x300/png?text=Kopi',
      );
      expect(
        config.resolveMediaUrl('/storage/menus/mn-01.jpg'),
        'http://localhost:4010/storage/menus/mn-01.jpg',
      );
      expect(
        config.resolveMediaUrl('storage/menus/mn-02.jpg'),
        'http://localhost:4010/storage/menus/mn-02.jpg',
      );

      final emulatorConfig = AppConfig(apiBaseUrl: 'http://10.0.2.2:8000/api/v1');
      expect(
        emulatorConfig.resolveMediaUrl('http://localhost/storage/menus/mn-01.jpg'),
        'http://10.0.2.2:8000/storage/menus/mn-01.jpg',
      );

      final lanConfig = AppConfig(apiBaseUrl: 'http://192.168.1.10:8000/api/v1');
      expect(
        lanConfig.resolveMediaUrl(
          'http://127.0.0.1:8000/storage/profile-photos/a.png',
        ),
        'http://192.168.1.10:8000/storage/profile-photos/a.png',
      );

      final localhostPortConfig = AppConfig(
        apiBaseUrl: 'http://localhost:8000/api/v1',
      );
      expect(
        localhostPortConfig.resolveMediaUrl(
          'http://localhost/storage/menus/mn-01.jpg',
        ),
        'http://localhost:8000/storage/menus/mn-01.jpg',
      );
      expect(
        emulatorConfig.resolveMediaUrl(
          'https://cdn.kopikita.test/menus/mn-01.jpg',
        ),
        'https://cdn.kopikita.test/menus/mn-01.jpg',
      );
    });

    test('OutletModel parses full/partial JSON and preserves metadata on merge',
        () {
      final fullOutlet = OutletModel.fromJson(const <String, dynamic>{
        'id': 1,
        'code': 'OUT-01',
        'name': 'KopiKita Sudirman Plaza',
        'location_detail': 'Lobby Utara, Gedung Sudirman Plaza',
        'open_time': '07:00:00',
        'close_time': '17:00:00',
        'is_open_now': true,
      });

      expect(fullOutlet.formattedOperatingHours, '07.00–17.00 WIB');

      final partialOutlet = OutletModel.fromJson(const <String, dynamic>{
        'id': 1,
        'code': 'OUT-01',
        'name': 'KopiKita Sudirman Plaza',
        'is_open_now': false,
      });

      final merged = fullOutlet.mergeWith(partialOutlet);
      expect(merged.locationDetail, 'Lobby Utara, Gedung Sudirman Plaza');
      expect(merged.formattedOperatingHours, '07.00–17.00 WIB');
      expect(merged.isOpenNow, isFalse);

      // Laravel OutletResource returns `is_active` instead of `is_open_now`.
      final laravelClosedOutlet = OutletModel.fromJson(const <String, dynamic>{
        'id': 1,
        'code': 'OUT-01',
        'name': 'KopiKita Sudirman Plaza',
        'is_active': false,
      });
      expect(laravelClosedOutlet.isOpenNow, isFalse);

      final laravelOpenOutlet = OutletModel.fromJson(const <String, dynamic>{
        'id': 1,
        'code': 'OUT-01',
        'name': 'KopiKita Sudirman Plaza',
        'is_active': true,
      });
      expect(laravelOpenOutlet.isOpenNow, isTrue);

      final precedenceOutlet = OutletModel.fromJson(const <String, dynamic>{
        'id': 1,
        'code': 'OUT-01',
        'name': 'KopiKita Sudirman Plaza',
        'is_open_now': false,
        'is_active': true,
      });
      expect(precedenceOutlet.isOpenNow, isFalse);
    });

    test('CategoryIconResolver maps backend icons and slugs to Lucide icons',
        () {
      expect(
        CategoryIconResolver.resolve('coffee'),
        LucideIcons.coffee,
      );
      expect(
        CategoryIconResolver.resolve('coffee-bean'),
        LucideIcons.bean,
      );
      expect(
        CategoryIconResolver.resolve('cup-soda'),
        LucideIcons.cupSoda,
      );
      expect(
        CategoryIconResolver.resolve('croissant'),
        LucideIcons.croissant,
      );
      expect(
        CategoryIconResolver.resolve(null, slug: 'non-kopi'),
        LucideIcons.cupSoda,
      );
      expect(
        CategoryIconResolver.resolve(null, slug: 'roti-camilan'),
        LucideIcons.croissant,
      );
    });
  });

  group('CategoryIconResolver (web lucide parity)', () {
    test('maps all 16 web admin Lucide icon keys', () {
      const expectedKeys = <String, IconData>{
        'coffee': LucideIcons.coffee,
        'cup-soda': LucideIcons.cupSoda,
        'milk': LucideIcons.milk,
        'egg-fried': LucideIcons.eggFried,
        'croissant': LucideIcons.croissant,
        'sandwich': LucideIcons.sandwich,
        'cake-slice': LucideIcons.cakeSlice,
        'cookie': LucideIcons.cookie,
        'donut': LucideIcons.donut,
        'ice-cream-cone': LucideIcons.iceCreamCone,
        'salad': LucideIcons.salad,
        'soup': LucideIcons.soup,
        'glass-water': LucideIcons.glassWater,
        'leaf': LucideIcons.leaf,
        'flame': LucideIcons.flame,
        'utensils': LucideIcons.utensils,
      };

      expectedKeys.forEach((key, expectedIcon) {
        expect(
          CategoryIconResolver.resolve(key),
          expectedIcon,
          reason: 'Expected "$key" to resolve to $expectedIcon',
        );
      });
    });

    test('maps legacy aliases and whitespace/case variants', () {
      expect(CategoryIconResolver.resolve('coffee-bean'), LucideIcons.bean);
      expect(CategoryIconResolver.resolve('coffee_bean'), LucideIcons.bean);
      expect(CategoryIconResolver.resolve('bean'), LucideIcons.bean);
      expect(CategoryIconResolver.resolve('cup_soda'), LucideIcons.cupSoda);
      expect(CategoryIconResolver.resolve('drink'), LucideIcons.cupSoda);
      expect(CategoryIconResolver.resolve('beverage'), LucideIcons.cupSoda);
      expect(CategoryIconResolver.resolve('bread'), LucideIcons.croissant);
      expect(CategoryIconResolver.resolve('bakery'), LucideIcons.croissant);
      expect(CategoryIconResolver.resolve('pastry'), LucideIcons.croissant);
      expect(CategoryIconResolver.resolve('cake'), LucideIcons.cakeSlice);
      expect(CategoryIconResolver.resolve('cake_slice'), LucideIcons.cakeSlice);
      expect(CategoryIconResolver.resolve('tea'), LucideIcons.leaf);
      expect(CategoryIconResolver.resolve('egg_fried'), LucideIcons.eggFried);
      expect(
        CategoryIconResolver.resolve('ice_cream_cone'),
        LucideIcons.iceCreamCone,
      );
      expect(
        CategoryIconResolver.resolve('glass_water'),
        LucideIcons.glassWater,
      );
      expect(CategoryIconResolver.resolve('  CUP-SODA  '), LucideIcons.cupSoda);
    });

    test('maps slug fallbacks and defaults to LucideIcons.coffee', () {
      expect(
        CategoryIconResolver.resolve(null, slug: 'kopi-klasik'),
        LucideIcons.bean,
      );
      expect(
        CategoryIconResolver.resolve('', slug: 'non-kopi'),
        LucideIcons.cupSoda,
      );
      expect(
        CategoryIconResolver.resolve('unknown-icon', slug: 'roti-camilan'),
        LucideIcons.croissant,
      );
      expect(
        CategoryIconResolver.resolve('unknown-icon', slug: 'unknown-slug'),
        LucideIcons.coffee,
      );
      expect(CategoryIconResolver.resolve(null), LucideIcons.coffee);
    });
  });

  group('MOB-02 HTTP contract tests', () {
    test('ApiClient parses /outlets, /categories, and /outlets/{id}/menus',
        () async {
      final capturedRequests = <http.Request>[];

      final mockHttp = MockClient((request) async {
        capturedRequests.add(request);
        if (request.url.path == '/api/v1/outlets') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Daftar outlet berhasil dimuat',
              'meta': <String, dynamic>{
                'server_time': '2026-11-23T08:02:10+07:00',
              },
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 1,
                  'code': 'OUT-01',
                  'name': 'KopiKita Sudirman Plaza',
                  'location_detail': 'Lobby Utara, Gedung Sudirman Plaza',
                  'open_time': '07:00:00',
                  'close_time': '17:00:00',
                  'is_open_now': true,
                },
                <String, dynamic>{
                  'id': 2,
                  'code': 'OUT-02',
                  'name': 'KopiKita Kuningan Tower',
                  'location_detail': 'Lt. 2 Food Promenade, Menara Kuningan',
                  'open_time': '07:00:00',
                  'close_time': '17:00:00',
                  'is_open_now': false,
                },
              ],
            }),
            200,
          );
        }

        if (request.url.path == '/api/v1/categories') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Daftar kategori berhasil dimuat',
              'meta': <String, dynamic>{
                'server_time': '2026-11-23T08:02:30+07:00',
              },
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 4,
                  'slug': 'roti-camilan',
                  'name': 'Roti & Camilan',
                  'icon': 'croissant',
                  'sort_order': 4,
                },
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

        if (request.url.path == '/api/v1/outlets/1/menus') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Katalog menu outlet berhasil dimuat',
              'meta': <String, dynamic>{
                'server_time': '2026-11-23T08:03:00+07:00',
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
                    'id': 10,
                    'code': 'MN-10',
                    'name': 'Butter Croissant',
                    'description': 'Pastry renyah berlapis mentega Prancis.',
                    'base_price': 22000,
                    'image_url': null,
                    'is_available': false,
                    'category': <String, dynamic>{
                      'id': 4,
                      'slug': 'roti-camilan',
                      'name': 'Roti & Camilan',
                      'icon': 'croissant',
                    },
                  },
                ],
              },
            }),
            200,
          );
        }

        return http.Response('Not Found', 404);
      });

      final client = ApiClient(config: AppConfig(), httpClient: mockHttp);

      final outletsResp = await client.getOutlets('test_token_123');
      expect(outletsResp.data, hasLength(2));
      expect(outletsResp.data[0].isOpenNow, isTrue);
      expect(outletsResp.data[1].isOpenNow, isFalse);

      final categoriesResp = await client.getCategories('test_token_123');
      expect(categoriesResp.data.map((c) => c.id), <int>[1, 4]);
      expect(categoriesResp.data[1].icon, 'croissant');

      final menusResp = await client.getOutletMenus(
        token: 'test_token_123',
        outletId: 1,
        categoryId: 4,
        search: 'Croissant',
      );

      expect(menusResp.data.outlet.id, 1);
      expect(menusResp.data.menus, hasLength(1));
      expect(menusResp.data.menus.first.imageUrl, isNull);
      expect(menusResp.data.menus.first.isAvailable, isFalse);

      for (final req in capturedRequests) {
        expect(req.headers['Authorization'], 'Bearer test_token_123');
      }
      expect(
        capturedRequests.last.url.queryParameters,
        <String, String>{'category_id': '4', 'search': 'Croissant'},
      );
    });
  });

  group('MOB-02 Widget tests — 3 outlets & 12-menu catalog', () {
    testWidgets('shows 3 outlets with server BUKA and TUTUP badges (BR-07)',
        (WidgetTester tester) async {
      final harness = await _createAuthenticatedHarness(
        mockOutletOpenOverrides: const <int, bool>{
          1: true,
          2: true,
          3: false,
        },
      );

      await tester.pumpWidget(
        KopiKitaApp(
          authController: harness.authController,
          catalogController: harness.catalogController,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pilih Outlet KopiKita'), findsOneWidget);
      expect(find.text('KopiKita Sudirman Plaza'), findsOneWidget);
      expect(find.text('KopiKita Kuningan Tower'), findsOneWidget);
      expect(find.text('KopiKita SCBD Hub'), findsOneWidget);
      expect(find.text('BUKA'), findsNWidgets(2));
      expect(find.text('TUTUP'), findsOneWidget);

      harness.dispose();
    });

    testWidgets(
        'OUT-01 catalog displays 4 category tabs with >=48dp touch targets and dimmed sold-out Butter Croissant (BR-04)',
        (WidgetTester tester) async {
      final harness = await _createAuthenticatedHarness();

      await tester.pumpWidget(
        KopiKitaApp(
          authController: harness.authController,
          catalogController: harness.catalogController,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('outlet_card_1')));
      await tester.pumpAndSettle();

      expect(find.text('Menampilkan 12 menu'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('category_tab_all')),
          matching: find.text('Semua'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('category_tab_1')),
          matching: find.text('Kopi Susu'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('category_tab_2')),
          matching: find.text('Kopi Klasik'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('category_tab_3')),
          matching: find.text('Non-Kopi'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('category_tab_4')),
          matching: find.text('Roti & Camilan'),
        ),
        findsOneWidget,
      );

      expect(find.byIcon(LucideIcons.layoutGrid), findsOneWidget);
      expect(find.byIcon(LucideIcons.bean), findsAtLeast(1));
      expect(find.byIcon(LucideIcons.cupSoda), findsAtLeast(1));
      expect(find.byIcon(LucideIcons.croissant), findsAtLeast(1));

      for (final tabKey in const <Key>[
        Key('category_tab_all'),
        Key('category_tab_1'),
        Key('category_tab_2'),
        Key('category_tab_3'),
        Key('category_tab_4'),
      ]) {
        final tabSize = tester.getSize(find.byKey(tabKey));
        expect(tabSize.width, greaterThanOrEqualTo(48));
        expect(tabSize.height, greaterThanOrEqualTo(48));
      }

      await tester.ensureVisible(find.byKey(const Key('category_tab_4')));
      await tester.tap(find.byKey(const Key('category_tab_4')));
      await tester.pumpAndSettle();

      expect(find.text('Menampilkan 3 menu'), findsOneWidget);
      expect(find.text('Butter Croissant'), findsOneWidget);
      expect(find.text('Chocolate Danish'), findsOneWidget);
      expect(find.text('Smoked Beef & Cheese Sandwich'), findsOneWidget);

      final soldOutOpacity = tester.widget<Opacity>(
        find.byKey(const Key('menu_card_opacity_10')),
      );
      expect(soldOutOpacity.opacity, 0.58);
      expect(find.byKey(const Key('menu_sold_out_badge_10')), findsOneWidget);

      final soldOutButton = tester.widget<FilledButton>(
        find.byKey(const Key('menu_add_button_10')),
      );
      expect(soldOutButton.onPressed, isNull);
      final soldOutButtonSize =
          tester.getSize(find.byKey(const Key('menu_add_button_10')));
      expect(soldOutButtonSize.width, greaterThanOrEqualTo(48));
      expect(soldOutButtonSize.height, greaterThanOrEqualTo(48));

      final availableOpacity = tester.widget<Opacity>(
        find.byKey(const Key('menu_card_opacity_11')),
      );
      expect(availableOpacity.opacity, 1.0);
      final availableButton = tester.widget<FilledButton>(
        find.byKey(const Key('menu_add_button_11')),
      );
      expect(availableButton.onPressed, isNotNull);

      harness.dispose();
    });

    testWidgets(
        'OUT-02 marks Iced Matcha Latte sold out while Butter Croissant remains available (BR-04)',
        (WidgetTester tester) async {
      final harness = await _createAuthenticatedHarness();

      await tester.pumpWidget(
        KopiKitaApp(
          authController: harness.authController,
          catalogController: harness.catalogController,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('outlet_card_2')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('category_tab_3')));
      await tester.pumpAndSettle();

      final matchaOpacity = tester.widget<Opacity>(
        find.byKey(const Key('menu_card_opacity_7')),
      );
      expect(matchaOpacity.opacity, 0.58);
      expect(find.byKey(const Key('menu_sold_out_badge_7')), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('menu_add_button_7')))
            .onPressed,
        isNull,
      );

      await tester.ensureVisible(find.byKey(const Key('category_tab_4')));
      await tester.tap(find.byKey(const Key('category_tab_4')));
      await tester.pumpAndSettle();

      final croissantOpacity = tester.widget<Opacity>(
        find.byKey(const Key('menu_card_opacity_10')),
      );
      expect(croissantOpacity.opacity, 1.0);
      expect(find.byKey(const Key('menu_sold_out_badge_10')), findsNothing);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('menu_add_button_10')))
            .onPressed,
        isNotNull,
      );

      harness.dispose();
    });

    testWidgets('debounced search filters menus and Reset Filter restores all 12',
        (WidgetTester tester) async {
      final harness = await _createAuthenticatedHarness();

      await tester.pumpWidget(
        KopiKitaApp(
          authController: harness.authController,
          catalogController: harness.catalogController,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('outlet_card_1')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('menu_search_field')),
        'Matcha',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text('Menampilkan 1 menu'), findsOneWidget);
      expect(find.text('Iced Matcha Latte'), findsOneWidget);
      expect(find.text('Es Kopi Susu Gula Aren'), findsNothing);

      await tester.enterText(
        find.byKey(const Key('menu_search_field')),
        'Menu Tidak Ada',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(
        find.text('Menu tidak ditemukan untuk filter saat ini.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('catalog_reset_filter_button')));
      await tester.pumpAndSettle();

      expect(find.text('Menampilkan 12 menu'), findsOneWidget);

      harness.dispose();
    });

    testWidgets(
        'renders Coffee icon placeholder without Image widget when image_url is null',
        (WidgetTester tester) async {
      const menu = MenuModel(
        id: 99,
        code: 'MN-99',
        name: 'Espresso Klasik',
        description: 'Single origin espresso tanpa gambar.',
        basePrice: 18000,
        imageUrl: null,
        isAvailable: true,
        category: CategoryModel(
          id: 2,
          slug: 'kopi-klasik',
          name: 'Kopi Klasik',
          icon: 'coffee-bean',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildKopiKitaLightTheme(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: MenuItemCard(
                menu: menu,
                isOutletOpen: true,
                resolvedImageUrl: null,
                onAddPressed: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('menu_image_placeholder_99')), findsOneWidget);
      expect(find.byIcon(LucideIcons.coffee), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets(
        'closed outlet displays 07.00–17.00 WIB banner and disables add buttons (BR-07)',
        (WidgetTester tester) async {
      final harness = await _createAuthenticatedHarness(
        mockOutletOpenOverrides: const <int, bool>{
          1: true,
          2: true,
          3: false,
        },
      );

      await tester.pumpWidget(
        KopiKitaApp(
          authController: harness.authController,
          catalogController: harness.catalogController,
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('outlet_card_3')));
      await tester.tap(find.byKey(const Key('outlet_card_3')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('outlet_closed_banner')), findsOneWidget);
      expect(find.text('Outlet sedang tutup'), findsOneWidget);
      expect(
        find.text('Pemesanan hanya diterima pukul 07.00–17.00 WIB.'),
        findsOneWidget,
      );

      final firstAddButton = tester.widget<FilledButton>(
        find.byKey(const Key('menu_add_button_1')),
      );
      expect(firstAddButton.onPressed, isNull);

      harness.dispose();
    });

    testWidgets(
        '401 UNAUTHENTICATED during catalog fetch returns user to LoginScreen',
        (WidgetTester tester) async {
      var rejectMenusWith401 = false;
      final mockHttp = MockClient((request) async {
        if (request.url.path == '/api/v1/auth/login') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'Login berhasil',
              'meta': <String, dynamic>{
                'server_time': '2026-11-23T08:00:00+07:00',
              },
              'data': <String, dynamic>{
                'token': 'expired_soon_token',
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
        if (request.url.path == '/api/v1/outlets') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'OK',
              'meta': <String, dynamic>{
                'server_time': '2026-11-23T08:00:00+07:00',
              },
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 1,
                  'code': 'OUT-01',
                  'name': 'KopiKita Sudirman Plaza',
                  'location_detail': 'Lobby Utara, Gedung Sudirman Plaza',
                  'open_time': '07:00:00',
                  'close_time': '17:00:00',
                  'is_open_now': true,
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path == '/api/v1/categories') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'message': 'OK',
              'meta': <String, dynamic>{
                'server_time': '2026-11-23T08:00:00+07:00',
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
        if (request.url.path == '/api/v1/outlets/1/menus' &&
            rejectMenusWith401) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': false,
              'error': <String, dynamic>{
                'code': 'UNAUTHENTICATED',
                'message': 'Sesi telah berakhir. Silakan masuk kembali.',
              },
            }),
            401,
          );
        }
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'message': 'OK',
            'data': null,
          }),
          200,
        );
      });

      final config = AppConfig(useMockApi: false);
      final apiClient = ApiClient(config: config, httpClient: mockHttp);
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
      );

      await tester.pumpWidget(
        KopiKitaApp(
          authController: authController,
          catalogController: catalogController,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('KopiKita Sudirman Plaza'), findsOneWidget);
      rejectMenusWith401 = true;

      await tester.tap(find.byKey(const Key('outlet_card_1')));
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke Akun Pelanggan'), findsOneWidget);
      expect(
        find.text('Sesi telah berakhir. Silakan masuk kembali.'),
        findsOneWidget,
      );

      catalogController.dispose();
      authController.dispose();
    });

    testWidgets(
        'switches outlet from OutletSwitcherSheet and toggles Dark Mode cleanly',
        (WidgetTester tester) async {
      final harness = await _createAuthenticatedHarness();

      await tester.pumpWidget(
        KopiKitaApp(
          authController: harness.authController,
          catalogController: harness.catalogController,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('outlet_card_1')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('outlet_switcher_button')));
      await tester.pumpAndSettle();

      expect(find.text('Ganti Outlet KopiKita'), findsOneWidget);
      await tester.tap(find.byKey(const Key('switcher_outlet_2')));
      await tester.pumpAndSettle();

      expect(find.text('KopiKita Kuningan Tower'), findsOneWidget);
      expect(harness.catalogController.selectedOutlet?.id, 2);

      // Theme toggle moved out of MenuCatalogScreen AppBar; switching to Dark Mode
      // via AuthController still renders MenuCatalogScreen cleanly.
      harness.authController.toggleThemeMode(Brightness.light);
      await tester.pumpAndSettle();

      expect(harness.authController.themeMode, ThemeMode.dark);
      expect(find.byIcon(LucideIcons.sun), findsNothing);
      expect(tester.takeException(), isNull);

      harness.dispose();
    });

    testWidgets(
        'renders clean AppBar without theme toggle and full non-truncated outlet header card at 360x800 and 375x812 (Light & Dark)',
        (WidgetTester tester) async {
      addTearDown(tester.view.reset);

      for (final viewport in const <Size>[
        Size(360, 800),
        Size(375, 812),
        Size(760, 900),
      ]) {
        for (final themeMode in const <ThemeMode>[
          ThemeMode.light,
          ThemeMode.dark,
        ]) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;

          final harness = await _createAuthenticatedHarness();
          if (themeMode == ThemeMode.dark) {
            harness.authController.toggleThemeMode(Brightness.light);
          } else {
            harness.authController.toggleThemeMode(Brightness.dark);
          }

          await tester.pumpWidget(
            KopiKitaApp(
              authController: harness.authController,
              catalogController: harness.catalogController,
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const Key('outlet_card_1')));
          await tester.pumpAndSettle();

          expect(
            find.descendant(
              of: find.byType(AppBar),
              matching: find.text('Katalog Menu'),
            ),
            findsOneWidget,
          );
          expect(find.byKey(const Key('catalog_cart_button')), findsOneWidget);
          expect(find.byIcon(LucideIcons.sun), findsNothing);
          expect(find.byIcon(LucideIcons.moon), findsNothing);

          expect(find.byKey(const Key('outlet_switcher_button')), findsOneWidget);
          final nameFinder = find.byKey(const Key('catalog_outlet_name'));
          final hoursFinder = find.byKey(const Key('catalog_outlet_hours'));
          expect(nameFinder, findsOneWidget);
          expect(hoursFinder, findsOneWidget);

          expect(tester.widget<Text>(nameFinder).data, 'KopiKita Sudirman Plaza');
          expect(
            tester.widget<Text>(hoursFinder).data,
            'OUT-01 • 07.00–17.00 WIB',
          );

          final nameParagraph = tester.renderObject<RenderParagraph>(nameFinder);
          final hoursParagraph =
              tester.renderObject<RenderParagraph>(hoursFinder);
          expect(nameParagraph.didExceedMaxLines, isFalse);
          expect(hoursParagraph.didExceedMaxLines, isFalse);
          expect(tester.takeException(), isNull);

          await tester.tap(find.byKey(const Key('outlet_switcher_button')));
          await tester.pumpAndSettle();
          expect(find.text('Ganti Outlet KopiKita'), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
          harness.dispose();
        }
      }
    });

    testWidgets(
        'MenuItemCard renders Rupiah price strictly on 1 single line at 360x800 and 2-column >=760 in Light & Dark Mode',
        (WidgetTester tester) async {
      addTearDown(tester.view.reset);

      const menuRegular = MenuModel(
        id: 101,
        code: 'MN-101',
        name: 'Es Kopi Susu Gula Aren',
        description: 'Espresso house blend dengan gula aren organik.',
        basePrice: 22000,
        imageUrl: null,
        isAvailable: true,
        category: CategoryModel(
          id: 1,
          slug: 'kopi-susu',
          name: 'Kopi Susu',
          icon: 'coffee',
        ),
      );
      const menuHighPrice = MenuModel(
        id: 102,
        code: 'MN-102',
        name: 'Paket Kopi Literan Premium',
        description: 'Botol 1 liter untuk dinikmati bersama rekan kerja.',
        basePrice: 125000,
        imageUrl: null,
        isAvailable: true,
        category: CategoryModel(
          id: 1,
          slug: 'kopi-susu',
          name: 'Kopi Susu',
          icon: 'coffee',
        ),
      );
      const menuMaxQty = MenuModel(
        id: 103,
        code: 'MN-103',
        name: 'Cold Brew Reserve Single Origin',
        description: 'Diseduh dingin 18 jam dari biji Arabika pilihan.',
        basePrice: 125000,
        imageUrl: null,
        isAvailable: true,
        category: CategoryModel(
          id: 2,
          slug: 'kopi-klasik',
          name: 'Kopi Klasik',
          icon: 'coffee-bean',
        ),
      );

      for (final themeData in <ThemeData>[
        buildKopiKitaLightTheme(),
        buildKopiKitaDarkTheme(),
      ]) {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            theme: themeData,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: <Widget>[
                    MenuItemCard(
                      menu: menuRegular,
                      isOutletOpen: true,
                      resolvedImageUrl: null,
                      quantity: 0,
                      onAddPressed: () {},
                    ),
                    const SizedBox(height: 12),
                    MenuItemCard(
                      menu: menuHighPrice,
                      isOutletOpen: true,
                      resolvedImageUrl: null,
                      quantity: 0,
                      onAddPressed: () {},
                    ),
                    const SizedBox(height: 12),
                    MenuItemCard(
                      menu: menuMaxQty,
                      isOutletOpen: true,
                      resolvedImageUrl: null,
                      quantity: 5,
                      onAddPressed: () {},
                      onIncrement: () {},
                      onDecrement: () {},
                      onMaxLimitTap: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('menu_price_101')), findsOneWidget);
        expect(find.byKey(const Key('menu_price_102')), findsOneWidget);
        expect(find.byKey(const Key('menu_price_103')), findsOneWidget);
        expect(
          find.byKey(const Key('menu_stepper_max_hint_103')),
          findsOneWidget,
        );
        expect(
          find.text(CartController.maxQuantityFeedbackMessage),
          findsOneWidget,
        );

        for (final id in const <int>[101, 102, 103]) {
          final priceFinder = find.byKey(Key('menu_price_$id'));
          final fittedBoxFinder = find.ancestor(
            of: priceFinder,
            matching: find.byType(FittedBox),
          );
          final priceParagraph = tester.renderObject<RenderParagraph>(
            priceFinder,
          );
          final fittedBoxSize = tester.getSize(fittedBoxFinder.first);
          final painter = TextPainter(
            text: priceParagraph.text,
            textDirection: TextDirection.ltr,
            maxLines: priceParagraph.maxLines,
          )..layout(maxWidth: priceParagraph.constraints.maxWidth);
          expect(painter.computeLineMetrics().length, 1);
          expect(priceParagraph.didExceedMaxLines, isFalse);
          expect(tester.getSize(priceFinder).height, lessThan(32));
          expect(fittedBoxSize.width, greaterThanOrEqualTo(80));
        }
        expect(tester.takeException(), isNull);

        // Verify 2-column layout at 760px width without overflow or wrapping.
        tester.view.physicalSize = const Size(760, 800);
        tester.view.devicePixelRatio = 1.0;
        await tester.pumpWidget(
          MaterialApp(
            theme: themeData,
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: MenuItemCard(
                        menu: menuRegular,
                        isOutletOpen: true,
                        resolvedImageUrl: null,
                        quantity: 0,
                        onAddPressed: () {},
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: MenuItemCard(
                        menu: menuMaxQty,
                        isOutletOpen: true,
                        resolvedImageUrl: null,
                        quantity: 5,
                        onAddPressed: () {},
                        onIncrement: () {},
                        onDecrement: () {},
                        onMaxLimitTap: () {},
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final id in const <int>[101, 103]) {
          final priceFinder = find.byKey(Key('menu_price_$id'));
          final priceParagraph = tester.renderObject<RenderParagraph>(
            priceFinder,
          );
          final painter = TextPainter(
            text: priceParagraph.text,
            textDirection: TextDirection.ltr,
            maxLines: priceParagraph.maxLines,
          )..layout(maxWidth: priceParagraph.constraints.maxWidth);
          expect(painter.computeLineMetrics().length, 1);
          expect(priceParagraph.didExceedMaxLines, isFalse);
          expect(tester.getSize(priceFinder).height, lessThan(32));
        }
        expect(tester.takeException(), isNull);
      }
    });
  });
}
