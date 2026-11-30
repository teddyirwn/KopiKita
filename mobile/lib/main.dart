import 'package:flutter/material.dart';

import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'core/storage/token_storage.dart';
import 'core/theme/kopikita_theme.dart';
import 'features/account/controllers/account_controller.dart';
import 'features/account/data/account_repository.dart';
import 'features/auth/controllers/auth_controller.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/cart/controllers/cart_controller.dart';
import 'features/catalog/controllers/catalog_controller.dart';
import 'features/catalog/data/catalog_repository.dart';
import 'features/catalog/screens/outlet_selection_screen.dart';
import 'features/orders/controllers/order_controller.dart';
import 'features/orders/data/order_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KopiKitaApp());
}

class KopiKitaApp extends StatefulWidget {
  const KopiKitaApp({
    super.key,
    AuthController? authController,
    CatalogController? catalogController,
    CartController? cartController,
    OrderController? orderController,
    AccountController? accountController,
  })  : _injectedAuthController = authController,
        _injectedCatalogController = catalogController,
        _injectedCartController = cartController,
        _injectedOrderController = orderController,
        _injectedAccountController = accountController;

  final AuthController? _injectedAuthController;
  final CatalogController? _injectedCatalogController;
  final CartController? _injectedCartController;
  final OrderController? _injectedOrderController;
  final AccountController? _injectedAccountController;

  @override
  State<KopiKitaApp> createState() => _KopiKitaAppState();
}

class _KopiKitaAppState extends State<KopiKitaApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final AuthController _authController;
  late final bool _ownsAuthController;
  late final CatalogController _catalogController;
  late final bool _ownsCatalogController;
  late final CartController _cartController;
  late final bool _ownsCartController;
  late final OrderController _orderController;
  late final bool _ownsOrderController;
  late final AccountController _accountController;
  late final bool _ownsAccountController;
  bool _wasAuthenticated = false;

  @override
  void initState() {
    super.initState();
    if (widget._injectedAuthController != null) {
      _authController = widget._injectedAuthController!;
      _ownsAuthController = false;
    } else {
      final config = AppConfig();
      final apiClient = ApiClient(config: config);
      final tokenStorage = TokenStorage();
      _authController = AuthController(
        config: config,
        apiClient: apiClient,
        tokenStorage: tokenStorage,
      );
      _ownsAuthController = true;
      _authController.restoreSession();
    }

    if (widget._injectedCatalogController != null) {
      _catalogController = widget._injectedCatalogController!;
      _ownsCatalogController = false;
    } else {
      final repository = CatalogRepository(apiClient: _authController.apiClient);
      _catalogController = CatalogController(
        repository: repository,
        tokenProvider: () => _authController.token,
        onUnauthorized: _authController.handleUnauthorized,
        onServerTimeUpdated: _authController.updateServerTime,
      );
      _ownsCatalogController = true;
    }

    if (widget._injectedCartController != null) {
      _cartController = widget._injectedCartController!;
      _ownsCartController = false;
    } else {
      _cartController = CartController();
      _ownsCartController = true;
    }

    if (widget._injectedOrderController != null) {
      _orderController = widget._injectedOrderController!;
      _ownsOrderController = false;
    } else {
      final orderRepository = OrderRepository(
        apiClient: _authController.apiClient,
      );
      _orderController = OrderController(
        repository: orderRepository,
        tokenProvider: () => _authController.token,
        onUnauthorized: _authController.handleUnauthorized,
        onServerTimeUpdated: _authController.updateServerTime,
      );
      _ownsOrderController = true;
    }

    if (widget._injectedAccountController != null) {
      _accountController = widget._injectedAccountController!;
      _ownsAccountController = false;
    } else {
      final accountRepository = AccountRepository(
        apiClient: _authController.apiClient,
      );
      _accountController = AccountController(
        repository: accountRepository,
        tokenProvider: () => _authController.token,
        onUserUpdated: _authController.updateCurrentUser,
        onUnauthorized: _authController.handleUnauthorized,
        onServerTimeUpdated: _authController.updateServerTime,
      );
      _ownsAccountController = true;
    }

    _wasAuthenticated = _authController.isAuthenticated;
    _authController.addListener(_handleAuthStateChange);
    _catalogController.addListener(_handleCatalogChange);
  }

  void _handleCatalogChange() {
    _cartController.syncOutlets(_catalogController.outlets);
    final selectedOutlet = _catalogController.selectedOutlet;
    if (selectedOutlet != null) {
      _cartController.syncOutlet(selectedOutlet);
      _cartController.syncMenusForOutlet(
        outletId: selectedOutlet.id,
        menus: _catalogController.menus,
      );
    }
  }

  void _handleAuthStateChange() {
    final isAuthenticated = _authController.isAuthenticated;
    if (_wasAuthenticated && !isAuthenticated) {
      _cartController.clear();
      _catalogController.reset();
      _orderController.reset();
      _accountController.reset();
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    }
    _wasAuthenticated = isAuthenticated;
  }

  @override
  void dispose() {
    _catalogController.removeListener(_handleCatalogChange);
    _authController.removeListener(_handleAuthStateChange);
    if (_ownsAccountController) {
      _accountController.dispose();
    }
    if (_ownsOrderController) {
      _orderController.dispose();
    }
    if (_ownsCartController) {
      _cartController.dispose();
    }
    if (_ownsCatalogController) {
      _catalogController.dispose();
    }
    if (_ownsAuthController) {
      _authController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _authController,
      builder: (context, _) {
        final disableAnimations = MediaQuery.disableAnimationsOf(context);
        return MaterialApp(
          navigatorKey: _navigatorKey,
          title: 'KopiKita Pre-Order',
          debugShowCheckedModeBanner: false,
          themeMode: _authController.themeMode,
          theme: buildKopiKitaLightTheme(),
          darkTheme: buildKopiKitaDarkTheme(),
          home: AnimatedSwitcher(
            duration: disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 200),
            child: _buildRootScreen(),
          ),
        );
      },
    );
  }

  Widget _buildRootScreen() {
    if (_authController.isInitializing) {
      return const _SplashLoadingScreen();
    }
    if (_authController.isAuthenticated) {
      return OutletSelectionScreen(
        authController: _authController,
        catalogController: _catalogController,
        cartController: _cartController,
        orderController: _orderController,
        accountController: _accountController,
      );
    }
    return LoginScreen(authController: _authController);
  }
}

class _SplashLoadingScreen extends StatelessWidget {
  const _SplashLoadingScreen();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text('Memuat sesi KopiKita...', style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
