import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/config/app_config.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/core/theme/kopikita_theme.dart';
import 'package:mobile/features/auth/controllers/auth_controller.dart';
import 'package:mobile/features/cart/controllers/cart_controller.dart';
import 'package:mobile/features/cart/models/cart_item_model.dart';
import 'package:mobile/features/catalog/controllers/catalog_controller.dart';
import 'package:mobile/features/catalog/data/catalog_repository.dart';
import 'package:mobile/features/catalog/models/category_model.dart';
import 'package:mobile/features/catalog/models/menu_model.dart';
import 'package:mobile/features/catalog/models/outlet_model.dart';
import 'package:mobile/main.dart';

class _CartTestHarness {
  _CartTestHarness({
    required this.authController,
    required this.catalogController,
    required this.cartController,
  });

  final AuthController authController;
  final CatalogController catalogController;
  final CartController cartController;

  void dispose() {
    cartController.dispose();
    catalogController.dispose();
    authController.dispose();
  }
}

Future<_CartTestHarness> _createAuthenticatedHarness({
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
  final cartController = CartController();

  return _CartTestHarness(
    authController: authController,
    catalogController: catalogController,
    cartController: cartController,
  );
}

const OutletModel _outlet1 = OutletModel(
  id: 1,
  code: 'OUT-01',
  name: 'KopiKita Sudirman Plaza',
  locationDetail: 'Lobby Utara, Gedung Sudirman Plaza',
  isOpenNow: true,
);

const OutletModel _outlet2 = OutletModel(
  id: 2,
  code: 'OUT-02',
  name: 'KopiKita Kuningan Tower',
  locationDetail: 'Lt. 2 Food Promenade, Menara Kuningan',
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

const MenuModel _menuSoldOut = MenuModel(
  id: 10,
  code: 'MN-10',
  name: 'Butter Croissant',
  description: 'Pastry renyah berlapis.',
  basePrice: 22000,
  imageUrl: null,
  isAvailable: false,
  category: CategoryModel(
    id: 4,
    slug: 'roti-camilan',
    name: 'Roti & Camilan',
    icon: 'croissant',
    sortOrder: 4,
  ),
);

void main() {
  setUpAll(() {
    KopiKitaTypography.useRuntimeGoogleFonts = false;
  });

  group('MOB-03 CartItemModel & CartController unit tests', () {
    test('calculates subtotal, totalItemCount, totalAmount, and clears cleanly',
        () {
      final cart = CartController();
      expect(cart.isEmpty, isTrue);
      expect(cart.canCheckout, isFalse);

      expect(
        cart.addItem(outlet: _outlet1, menu: _menuAren),
        CartAddStatus.added,
      );
      expect(
        cart.addItem(outlet: _outlet1, menu: _menuAren),
        CartAddStatus.added,
      );
      expect(
        cart.addItem(outlet: _outlet1, menu: _menuPandan),
        CartAddStatus.added,
      );

      expect(cart.isNotEmpty, isTrue);
      expect(cart.uniqueMenuCount, 2);
      expect(cart.totalItemCount, 3);
      expect(cart.totalAmount, 22000 * 2 + 24000);
      expect(cart.items.first.subtotal, 44000);
      expect(cart.canCheckout, isTrue);

      cart.decrementItem(_menuPandan.id);
      expect(cart.quantityForMenu(_menuPandan.id), 0);
      expect(cart.totalItemCount, 2);
      expect(cart.totalAmount, 44000);

      cart.decrementItem(_menuAren.id);
      cart.decrementItem(_menuAren.id);
      expect(cart.isEmpty, isTrue);
      expect(cart.outlet, isNull);
      expect(cart.customerNote, isEmpty);

      cart.addItem(outlet: _outlet1, menu: _menuAren);
      cart.setCustomerNote('Es sedikit');
      cart.clear();
      expect(cart.isEmpty, isTrue);
      expect(cart.outlet, isNull);
      expect(cart.customerNote, isEmpty);

      cart.dispose();
    });

    test('enforces BR-03 max 5 portions per menu while allowing multi-menu 5+5',
        () {
      final cart = CartController();

      for (var i = 1; i <= 4; i++) {
        expect(
          cart.addItem(outlet: _outlet1, menu: _menuAren),
          CartAddStatus.added,
        );
      }
      expect(
        cart.addItem(outlet: _outlet1, menu: _menuAren),
        CartAddStatus.reachedMaxLimit,
      );
      expect(
        cart.addItem(outlet: _outlet1, menu: _menuAren),
        CartAddStatus.alreadyAtMaxLimit,
      );
      expect(
        cart.incrementItem(_menuAren.id),
        CartAddStatus.alreadyAtMaxLimit,
      );
      expect(cart.quantityForMenu(_menuAren.id), 5);
      expect(cart.isMenuAtMaxQuantity(_menuAren.id), isTrue);

      // Adding a second distinct menu up to 5 portions is allowed (5 + 5 = 10).
      for (var i = 1; i <= 4; i++) {
        expect(
          cart.addItem(outlet: _outlet1, menu: _menuPandan),
          CartAddStatus.added,
        );
      }
      expect(
        cart.addItem(outlet: _outlet1, menu: _menuPandan),
        CartAddStatus.reachedMaxLimit,
      );
      expect(cart.totalItemCount, 10);
      expect(cart.totalAmount, (22000 * 5) + (24000 * 5));

      cart.dispose();
    });

    test(
        'enforces single-outlet cart rule and scopes quantityForMenu by outletId',
        () {
      final cart = CartController();
      cart.addItem(outlet: _outlet1, menu: _menuAren);
      cart.setCustomerNote('Tanpa gula');

      expect(cart.requiresOutletSwitch(_outlet1.id), isFalse);
      expect(cart.requiresOutletSwitch(_outlet2.id), isTrue);

      expect(cart.quantityForMenu(_menuAren.id, outletId: _outlet1.id), 1);
      expect(cart.quantityForMenu(_menuAren.id, outletId: _outlet2.id), 0);

      // Adding from another outlet returns outletMismatch without mutating cart.
      expect(
        cart.addItem(outlet: _outlet2, menu: _menuPandan),
        CartAddStatus.outletMismatch,
      );
      expect(cart.outlet?.id, _outlet1.id);
      expect(cart.totalItemCount, 1);
      expect(cart.customerNote, 'Tanpa gula');

      // Confirmed replacement clears old items and customerNote.
      expect(
        cart.replaceOutletAndAdd(outlet: _outlet2, menu: _menuPandan),
        CartAddStatus.added,
      );
      expect(cart.outlet?.id, _outlet2.id);
      expect(cart.totalItemCount, 1);
      expect(cart.quantityForMenu(_menuAren.id), 0);
      expect(cart.quantityForMenu(_menuPandan.id, outletId: _outlet2.id), 1);
      expect(cart.customerNote, isEmpty);

      cart.dispose();
    });

    test('rejects unavailable menus and removes sold-out items cleanly (BR-04)',
        () {
      final cart = CartController();
      expect(
        cart.addItem(outlet: _outlet1, menu: _menuSoldOut),
        CartAddStatus.menuUnavailable,
      );
      expect(cart.isEmpty, isTrue);

      cart.addItem(outlet: _outlet1, menu: _menuAren);
      cart.addItem(outlet: _outlet1, menu: _menuPandan);
      expect(cart.canCheckout, isTrue);

      final updatedAren = MenuModel(
        id: _menuAren.id,
        code: _menuAren.code,
        name: _menuAren.name,
        description: _menuAren.description,
        basePrice: _menuAren.basePrice,
        imageUrl: _menuAren.imageUrl,
        isAvailable: false,
        category: _menuAren.category,
      );

      cart.syncMenusForOutlet(
        outletId: _outlet1.id,
        menus: <MenuModel>[updatedAren],
      );
      expect(cart.hasUnavailableItems, isTrue);
      expect(cart.unavailableItems.single.menu.id, _menuAren.id);
      expect(cart.canCheckout, isFalse);

      cart.removeUnavailableItems();
      expect(cart.hasUnavailableItems, isFalse);
      expect(cart.items.single.menu.id, _menuPandan.id);
      expect(cart.canCheckout, isTrue);

      cart.dispose();
    });

    test(
        'clamps customer_note to 200 chars, builds order payload, and disables checkout when closed (BR-07)',
        () {
      final cart = CartController();
      expect(() => cart.toOrderRequestPayload(), throwsStateError);

      cart.addItem(outlet: _outlet1, menu: _menuAren);
      cart.setCustomerNote('   ');
      expect(cart.normalizedCustomerNote, isNull);
      expect(
        cart.toOrderRequestPayload(),
        <String, dynamic>{
          'outlet_id': 1,
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'menu_id': 1, 'quantity': 1},
          ],
        },
      );

      final longNote = List<String>.filled(250, 'a').join();
      cart.setCustomerNote('  $longNote  ');
      expect(cart.customerNote.length, CartController.maxCustomerNoteLength);

      cart.setCustomerNote('  Es sedikit saja  ');
      expect(cart.normalizedCustomerNote, 'Es sedikit saja');
      expect(
        cart.toOrderRequestPayload(),
        <String, dynamic>{
          'outlet_id': 1,
          'customer_note': 'Es sedikit saja',
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'menu_id': 1, 'quantity': 1},
          ],
        },
      );

      cart.syncOutlets(<OutletModel>[
        _outlet1.copyWith(isOpenNow: false),
      ]);
      expect(cart.isOutletOpen, isFalse);
      expect(cart.canCheckout, isFalse);

      cart.dispose();
    });

    test('CartItemModel enforces quantity range 1..5', () {
      expect(
        () => CartItemModel(menu: _menuAren, quantity: 0),
        throwsAssertionError,
      );
      expect(
        () => CartItemModel(menu: _menuAren, quantity: 6),
        throwsAssertionError,
      );
      const item = CartItemModel(menu: _menuAren, quantity: 5);
      expect(item.isAtMaxQuantity, isTrue);
      expect(item.subtotal, 110000);
    });
  });

  group('MOB-03 Widget tests — Cart, single-outlet dialog, BR-03 & BR-07', () {
    testWidgets(
        'enforces single-outlet cart with confirmation dialog (Batal preserves, Kosongkan & Tambah replaces)',
        (WidgetTester tester) async {
      final harness = await _createAuthenticatedHarness();

      await tester.pumpWidget(
        KopiKitaApp(
          authController: harness.authController,
          catalogController: harness.catalogController,
          cartController: harness.cartController,
        ),
      );
      await tester.pumpAndSettle();

      // Open OUT-01 and add Es Kopi Susu Gula Aren (menu id 1).
      await tester.tap(find.byKey(const Key('outlet_card_1')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('menu_add_button_1')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('floating_cart_bar')), findsOneWidget);
      expect(find.byKey(const Key('menu_stepper_qty_1')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('menu_stepper_qty_1'))).data,
        '1',
      );
      expect(harness.cartController.outlet?.id, 1);

      // Switch to OUT-02 via OutletSwitcherSheet; menu 1 must show + Tambah (qty 0).
      await tester.tap(find.byKey(const Key('outlet_switcher_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('switcher_outlet_2')));
      await tester.pumpAndSettle();

      expect(find.text('KopiKita Kuningan Tower'), findsOneWidget);
      expect(find.byKey(const Key('menu_add_button_1')), findsOneWidget);
      expect(find.byKey(const Key('menu_stepper_qty_1')), findsNothing);

      // Tapping + Tambah on OUT-02 triggers single-outlet confirmation dialog.
      await tester.tap(find.byKey(const Key('menu_add_button_1')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('outlet_switch_confirm_dialog')),
        findsOneWidget,
      );
      expect(
        find.text('Ganti outlet dan kosongkan keranjang sebelumnya?'),
        findsOneWidget,
      );

      // Cancel keeps OUT-01 cart intact.
      await tester.tap(find.byKey(const Key('outlet_switch_cancel_button')));
      await tester.pumpAndSettle();

      expect(harness.cartController.outlet?.id, 1);
      expect(harness.cartController.totalItemCount, 1);
      expect(find.byKey(const Key('menu_add_button_1')), findsOneWidget);

      // Tap again and confirm replacement.
      await tester.tap(find.byKey(const Key('menu_add_button_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('outlet_switch_confirm_button')));
      await tester.pumpAndSettle();

      expect(harness.cartController.outlet?.id, 2);
      expect(harness.cartController.totalItemCount, 1);
      expect(find.byKey(const Key('menu_stepper_qty_1')), findsOneWidget);

      harness.dispose();
    });

    testWidgets(
        'stepper stops at 5 with "Maksimal 5 porsi per menu", >=48dp targets, and customer_note in CartScreen (BR-03)',
        (WidgetTester tester) async {
      final harness = await _createAuthenticatedHarness();

      await tester.pumpWidget(
        KopiKitaApp(
          authController: harness.authController,
          catalogController: harness.catalogController,
          cartController: harness.cartController,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('outlet_card_1')));
      await tester.pumpAndSettle();

      // Add menu 1 and increment up to 5.
      await tester.tap(find.byKey(const Key('menu_add_button_1')));
      await tester.pumpAndSettle();

      for (final key in const <Key>[
        Key('menu_stepper_decrement_1'),
        Key('menu_stepper_increment_1'),
      ]) {
        final size = tester.getSize(find.byKey(key));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }

      for (var i = 0; i < 4; i++) {
        await tester.tap(find.byKey(const Key('menu_stepper_increment_1')));
        await tester.pumpAndSettle();
      }

      expect(
        tester.widget<Text>(find.byKey(const Key('menu_stepper_qty_1'))).data,
        '5',
      );
      expect(find.byKey(const Key('menu_stepper_max_hint_1')), findsOneWidget);
      expect(find.text('Maksimal 5 porsi per menu'), findsOneWidget);
      expect(
        find.text('Maksimal 5 porsi per menu dalam satu pesanan.'),
        findsOneWidget,
      );

      final catalogIncButton = tester.widget<IconButton>(
        find.byKey(const Key('menu_stepper_increment_1')),
      );
      expect(catalogIncButton.onPressed, isNull);

      // Navigate to CartScreen via FloatingCartBar.
      await tester.tap(find.byKey(const Key('floating_cart_bar')));
      await tester.pumpAndSettle();

      expect(find.text('Keranjang Belanja'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('cart_stepper_qty_1'))).data,
        '5',
      );
      expect(find.byKey(const Key('cart_stepper_max_hint_1')), findsOneWidget);
      expect(find.text('Maksimal 5 porsi per menu'), findsOneWidget);

      final cartIncButton = tester.widget<IconButton>(
        find.byKey(const Key('cart_stepper_increment_1')),
      );
      expect(cartIncButton.onPressed, isNull);

      for (final key in const <Key>[
        Key('cart_stepper_decrement_1'),
        Key('cart_stepper_increment_1'),
        Key('cart_remove_item_1'),
      ]) {
        final size = tester.getSize(find.byKey(key));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }

      // Tapping the disabled + area shows SnackBar feedback without exceeding 5.
      await tester.tap(find.byKey(const Key('cart_stepper_increment_1')));
      await tester.pumpAndSettle();
      expect(harness.cartController.quantityForMenu(1), 5);
      expect(
        find.text('Maksimal 5 porsi per menu dalam satu pesanan.'),
        findsOneWidget,
      );

      // Enter optional customer_note and verify live counter & controller sync.
      await tester.ensureVisible(
        find.byKey(const Key('cart_customer_note_field')),
      );
      await tester.enterText(
        find.byKey(const Key('cart_customer_note_field')),
        'Es sedikit saja',
      );
      await tester.pumpAndSettle();

      expect(harness.cartController.customerNote, 'Es sedikit saja');
      expect(
        tester
            .widget<Text>(find.byKey(const Key('cart_customer_note_counter')))
            .data,
        '15/200',
      );

      // Decrementing from 5 to 4 clears the max hint and re-enables +.
      await tester.ensureVisible(
        find.byKey(const Key('cart_stepper_decrement_1')),
      );
      await tester.tap(find.byKey(const Key('cart_stepper_decrement_1')));
      await tester.pumpAndSettle();

      expect(harness.cartController.quantityForMenu(1), 4);
      expect(find.byKey(const Key('cart_stepper_max_hint_1')), findsNothing);
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const Key('cart_stepper_increment_1')),
            )
            .onPressed,
        isNotNull,
      );

      harness.dispose();
    });

    testWidgets(
        'closed outlet displays 07.00–17.00 WIB banner and disables checkout in CartScreen (BR-07)',
        (WidgetTester tester) async {
      final harness = await _createAuthenticatedHarness(
        mockOutletOpenOverrides: const <int, bool>{
          1: true,
          2: true,
          3: false,
        },
      );

      // Pre-populate cart for closed outlet 3 (e.g., outlet closed after adding).
      harness.cartController.addItem(
        outlet: const OutletModel(
          id: 3,
          code: 'OUT-03',
          name: 'KopiKita SCBD Hub',
          locationDetail: 'Lt. Mezzanine, Gedung SCBD Office Hub',
          isOpenNow: false,
        ),
        menu: _menuAren,
      );

      await tester.pumpWidget(
        KopiKitaApp(
          authController: harness.authController,
          catalogController: harness.catalogController,
          cartController: harness.cartController,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('floating_cart_bar')), findsOneWidget);
      await tester.tap(find.byKey(const Key('floating_cart_bar')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('cart_outlet_closed_banner')),
        findsOneWidget,
      );
      expect(find.text('Outlet sedang tutup'), findsOneWidget);
      expect(find.textContaining('07.00–17.00 WIB'), findsAtLeast(1));

      final checkoutButton = tester.widget<FilledButton>(
        find.byKey(const Key('cart_checkout_button')),
      );
      expect(checkoutButton.onPressed, isNull);
      expect(
        find.text('Outlet Tutup (Buka 07.00–17.00 WIB)'),
        findsOneWidget,
      );

      harness.dispose();
    });

    testWidgets(
        'renders cleanly at 375x812 in Light & Dark Mode without overflow and clears cart on logout',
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
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('outlet_card_1')));
      await tester.pumpAndSettle();

      // Add 2 items and max out menu 1 to 5 portions.
      await tester.tap(find.byKey(const Key('menu_add_button_1')));
      await tester.pumpAndSettle();
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.byKey(const Key('menu_stepper_increment_1')));
        await tester.pumpAndSettle();
      }
      // Let the BR-03 SnackBar dismiss so it does not cover lower cards at 375x812.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('menu_add_button_2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu_add_button_2')));
      await tester.pumpAndSettle();

      expect(harness.cartController.totalItemCount, 6);
      expect(tester.takeException(), isNull);

      // Open CartScreen at 375x812 in Light Mode.
      await tester.tap(find.byKey(const Key('floating_cart_bar')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('cart_checkout_button')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Switch to Dark Mode on CartScreen and verify no overflow.
      harness.authController.setThemeMode(ThemeMode.dark);
      await tester.pumpAndSettle();
      expect(harness.authController.themeMode, ThemeMode.dark);
      expect(tester.takeException(), isNull);

      // Navigate back to MainShellScreen and logout via Pengaturan tab.
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Kembali ke daftar outlet'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('nav_tab_settings')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('logout_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('logout_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('logout_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('logout_confirm_button')));
      await tester.pumpAndSettle();

      expect(harness.cartController.isEmpty, isTrue);
      expect(harness.cartController.customerNote, isEmpty);
      expect(find.text('Masuk ke Akun Pelanggan'), findsOneWidget);

      harness.dispose();
    });
  });
}
