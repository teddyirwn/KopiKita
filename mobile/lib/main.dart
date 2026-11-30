import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'core/storage/token_storage.dart';
import 'core/theme/kopikita_theme.dart';
import 'core/widgets/kopikita_brand_mark.dart';
import 'features/account/controllers/account_controller.dart';
import 'features/account/data/account_repository.dart';
import 'features/auth/controllers/auth_controller.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/cart/controllers/cart_controller.dart';
import 'features/catalog/controllers/catalog_controller.dart';
import 'features/catalog/data/catalog_repository.dart';
import 'features/navigation/screens/main_shell_screen.dart';
import 'features/notifications/controllers/push_notification_controller.dart';
import 'features/notifications/data/device_token_repository.dart';
import 'features/notifications/data/push_gateway.dart';
import 'features/orders/controllers/order_controller.dart';
import 'features/orders/data/order_repository.dart';
import 'features/orders/screens/order_ticket_screen.dart';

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
    PushGateway? pushGateway,
    PushNotificationController? pushNotificationController,
  })  : _injectedAuthController = authController,
        _injectedCatalogController = catalogController,
        _injectedCartController = cartController,
        _injectedOrderController = orderController,
        _injectedAccountController = accountController,
        _injectedPushGateway = pushGateway,
        _injectedPushNotificationController = pushNotificationController;

  final AuthController? _injectedAuthController;
  final CatalogController? _injectedCatalogController;
  final CartController? _injectedCartController;
  final OrderController? _injectedOrderController;
  final AccountController? _injectedAccountController;
  final PushGateway? _injectedPushGateway;
  final PushNotificationController? _injectedPushNotificationController;

  @override
  State<KopiKitaApp> createState() => _KopiKitaAppState();
}

class _KopiKitaAppState extends State<KopiKitaApp> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();
  final _ActiveRouteTracker _routeTracker = _ActiveRouteTracker();
  final RouteObserver<ModalRoute<void>> _routeObserver =
      RouteObserver<ModalRoute<void>>();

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
  late final PushNotificationController _pushNotificationController;
  late final bool _ownsPushNotificationController;

  bool _wasAuthenticated = false;
  bool _wasInitializing = true;
  int? _openingOrderId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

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

    if (widget._injectedPushNotificationController != null) {
      _pushNotificationController = widget._injectedPushNotificationController!;
      _ownsPushNotificationController = false;
    } else {
      final deviceTokenRepository = DeviceTokenRepository(
        apiClient: _authController.apiClient,
      );
      _pushNotificationController = PushNotificationController(
        gateway: widget._injectedPushGateway ?? FirebasePushGateway(),
        repository: deviceTokenRepository,
        isInitializingProvider: () => _authController.isInitializing,
        isAuthenticatedProvider: () => _authController.isAuthenticated,
        currentUserIdProvider: () => _authController.currentUser?.id,
        tokenProvider: () => _authController.token,
        onRefreshActiveOrders: () =>
            _orderController.loadActiveOrders(forceRefresh: true, silent: true),
        onRefreshOrderDetail: (orderId) =>
            _orderController.fetchOrderDetail(orderId),
        onOpenOrderTicket: _scheduleOpenOrderTicketFromNotification,
      );
      _ownsPushNotificationController = true;
    }

    _authController.setBeforeLogoutHook(
      _pushNotificationController.unregisterCurrentTokenBestEffort,
    );

    _wasAuthenticated = _authController.isAuthenticated;
    _wasInitializing = _authController.isInitializing;
    _authController.addListener(_handleAuthStateChange);
    _catalogController.addListener(_handleCatalogChange);

    unawaited(_initializePushNotifications());
  }

  Future<void> _initializePushNotifications() async {
    await _pushNotificationController.initialize();
    if (!mounted) {
      return;
    }
    if (!_authController.isInitializing) {
      if (_authController.isAuthenticated) {
        unawaited(
          _pushNotificationController.syncForAuthenticatedSession(
            requestPermissionIfNeeded: true,
          ),
        );
      }
      _pushNotificationController.flushPendingDeepLink();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_pushNotificationController.handleAppResumed());
    }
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
    final isInitializing = _authController.isInitializing;

    if (_wasAuthenticated && !isAuthenticated) {
      _pushNotificationController.clearSessionState();
      _cartController.clear();
      _catalogController.reset();
      _orderController.reset();
      _accountController.reset();
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    }

    if (!isInitializing) {
      if (isAuthenticated && (!_wasAuthenticated || _wasInitializing)) {
        unawaited(
          _pushNotificationController.syncForAuthenticatedSession(
            requestPermissionIfNeeded: true,
          ),
        );
      }
      _pushNotificationController.flushPendingDeepLink();
    }

    _wasAuthenticated = isAuthenticated;
    _wasInitializing = isInitializing;
  }

  Future<void> _scheduleOpenOrderTicketFromNotification(int orderId) {
    final completer = Completer<void>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        completer.complete();
        return;
      }
      unawaited(
        _openOrderTicketFromNotification(orderId).whenComplete(() {
          if (!completer.isCompleted) {
            completer.complete();
          }
        }),
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
    return completer.future;
  }

  Future<void> _openOrderTicketFromNotification(int orderId) async {
    if (!mounted ||
        _authController.isInitializing ||
        !_authController.isAuthenticated) {
      return;
    }
    if (_openingOrderId == orderId) {
      return;
    }

    final targetRouteName = OrderTicketScreen.routeNameFor(orderId);
    if (_routeTracker.currentRouteName == targetRouteName) {
      unawaited(_orderController.fetchOrderDetail(orderId));
      return;
    }

    _openingOrderId = orderId;
    try {
      final cached = _orderController.findOrderById(orderId);
      if (cached != null) {
        unawaited(_orderController.fetchOrderDetail(orderId));
        final navigator = _navigatorKey.currentState;
        if (navigator == null || !mounted || !_authController.isAuthenticated) {
          return;
        }
        unawaited(
          navigator.push(
            MaterialPageRoute<void>(
              settings: OrderTicketScreen.routeSettings(cached.id),
              builder: (_) => OrderTicketScreen(
                authController: _authController,
                orderController: _orderController,
                order: cached,
                refreshOnInit: true,
                backButtonLabel: 'Kembali ke Beranda',
                backButtonIcon: LucideIcons.store,
              ),
            ),
          ),
        );
        return;
      }

      final fetched = await _orderController.fetchOrderDetail(orderId);
      if (!mounted || !_authController.isAuthenticated) {
        return;
      }
      if (_routeTracker.currentRouteName == targetRouteName) {
        return;
      }

      if (fetched != null) {
        final navigator = _navigatorKey.currentState;
        if (navigator == null) {
          return;
        }
        unawaited(
          navigator.push(
            MaterialPageRoute<void>(
              settings: OrderTicketScreen.routeSettings(fetched.id),
              builder: (_) => OrderTicketScreen(
                authController: _authController,
                orderController: _orderController,
                order: fetched,
                refreshOnInit: false,
                backButtonLabel: 'Kembali ke Beranda',
                backButtonIcon: LucideIcons.store,
              ),
            ),
          ),
        );
        return;
      }

      _scaffoldMessengerKey.currentState?.showSnackBar(
        const SnackBar(
          content: Text(
            'Gagal membuka detail pesanan. Tarik untuk menyegarkan daftar pesanan.',
          ),
        ),
      );
      unawaited(
        _orderController.loadActiveOrders(forceRefresh: true, silent: true),
      );
    } finally {
      if (_openingOrderId == orderId) {
        _openingOrderId = null;
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _catalogController.removeListener(_handleCatalogChange);
    _authController.removeListener(_handleAuthStateChange);
    if (!_ownsAuthController) {
      _authController.setBeforeLogoutHook(null);
    }
    if (_ownsPushNotificationController) {
      unawaited(_pushNotificationController.dispose());
    }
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
          scaffoldMessengerKey: _scaffoldMessengerKey,
          navigatorObservers: <NavigatorObserver>[
            _routeTracker,
            _routeObserver,
          ],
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
      return MainShellScreen(
        authController: _authController,
        catalogController: _catalogController,
        cartController: _cartController,
        orderController: _orderController,
        accountController: _accountController,
        routeObserver: _routeObserver,
      );
    }
    return LoginScreen(authController: _authController);
  }
}

class _ActiveRouteTracker extends NavigatorObserver {
  final List<Route<dynamic>> _routeStack = <Route<dynamic>>[];

  String? get currentRouteName =>
      _routeStack.isEmpty ? null : _routeStack.last.settings.name;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routeStack.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routeStack.remove(route);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routeStack.remove(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null) {
      final index = _routeStack.indexOf(oldRoute);
      if (index != -1) {
        if (newRoute != null) {
          _routeStack[index] = newRoute;
        } else {
          _routeStack.removeAt(index);
        }
        return;
      }
    }
    if (newRoute != null) {
      _routeStack.add(newRoute);
    }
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
            const KopiKitaBrandMark(size: 64),
            const SizedBox(height: 18),
            CircularProgressIndicator(color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text('Memuat sesi KopiKita...', style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
