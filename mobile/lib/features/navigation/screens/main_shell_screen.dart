import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:lucide_icons_flutter/lucide_icons_500.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../../account/controllers/account_controller.dart';
import '../../account/data/account_repository.dart';
import '../../account/screens/edit_profile_screen.dart';
import '../../account/screens/settings_hub_screen.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../cart/controllers/cart_controller.dart';
import '../../catalog/controllers/catalog_controller.dart';
import '../../catalog/screens/outlet_selection_screen.dart';
import '../../orders/controllers/order_controller.dart';
import '../../orders/screens/order_history_screen.dart';

/// Authenticated root shell providing the 3-tab Material 3 bottom `NavigationBar`:
/// `Outlet & Menu`, `Status` (with live active-order badge), and `Pengaturan`.
/// Detail screens push above this shell on the root navigator so the navbar
/// automatically hides during menu browsing, cart checkout, and ticket tracking.
class MainShellScreen extends StatefulWidget {
  const MainShellScreen({
    super.key,
    required this.authController,
    required this.catalogController,
    required this.cartController,
    required this.orderController,
    this.accountController,
    this.routeObserver,
    this.initialTabIndex = 0,
    this.activeOrdersPollingInterval = const Duration(seconds: 5),
    this.enableActiveOrdersAutoPolling = true,
  });

  final AuthController authController;
  final CatalogController catalogController;
  final CartController cartController;
  final OrderController orderController;
  final AccountController? accountController;
  final RouteObserver<ModalRoute<void>>? routeObserver;
  final int initialTabIndex;
  final Duration activeOrdersPollingInterval;
  final bool enableActiveOrdersAutoPolling;

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen>
    with WidgetsBindingObserver, RouteAware {
  late int _selectedIndex;
  late final AccountController _accountController;
  late final bool _ownsAccountController;

  Timer? _activeOrdersPollingTimer;
  Future<void>? _inFlightActiveOrdersRefresh;
  ModalRoute<void>? _subscribedRoute;
  bool _isAppResumed = true;
  bool _isCoveredByChildRoute = false;
  bool _hasLoadedStatusTab = false;

  bool get _isCurrentRoute =>
      mounted &&
      !_isCoveredByChildRoute &&
      (ModalRoute.of(context)?.isCurrent ?? true);

  bool get _shouldPollActiveOrders =>
      widget.enableActiveOrdersAutoPolling &&
      _isAppResumed &&
      widget.orderController.activeOrders.isNotEmpty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedIndex = widget.initialTabIndex.clamp(0, 2);

    if (widget.accountController != null) {
      _accountController = widget.accountController!;
      _ownsAccountController = false;
    } else {
      _accountController = AccountController(
        repository: AccountRepository(apiClient: widget.authController.apiClient),
        tokenProvider: () => widget.authController.token,
        onUserUpdated: widget.authController.updateCurrentUser,
        onUnauthorized: widget.authController.handleUnauthorized,
        onServerTimeUpdated: widget.authController.updateServerTime,
      );
      _ownsAccountController = true;
    }

    widget.orderController.addListener(_onOrderControllerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      widget.catalogController.loadOutletsAndCategories();
      unawaited(_refreshActiveOrders(silent: false));
      if (_selectedIndex == 1) {
        _hasLoadedStatusTab = true;
        unawaited(
          widget.orderController.loadHistoryOrders(forceRefresh: true),
        );
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncRouteSubscription();
  }

  void _syncRouteSubscription() {
    final route = ModalRoute.of(context);
    final observer = widget.routeObserver;
    if (observer == null || route == null) {
      return;
    }
    if (_subscribedRoute == route) {
      return;
    }
    if (_subscribedRoute != null) {
      observer.unsubscribe(this);
    }
    observer.subscribe(this, route);
    _subscribedRoute = route;
  }

  @override
  void didPushNext() {
    _isCoveredByChildRoute = true;
    _cancelActiveOrdersPollingTimer();
  }

  @override
  void didPopNext() {
    _isCoveredByChildRoute = false;
    if (!mounted) {
      return;
    }
    if (_shouldPollActiveOrders && _inFlightActiveOrdersRefresh == null) {
      _scheduleNextActiveOrdersPoll();
    }
  }

  @override
  void didUpdateWidget(covariant MainShellScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.routeObserver != widget.routeObserver) {
      oldWidget.routeObserver?.unsubscribe(this);
      _subscribedRoute = null;
      _syncRouteSubscription();
    }
    if (oldWidget.orderController != widget.orderController) {
      oldWidget.orderController.removeListener(_onOrderControllerChanged);
      widget.orderController.addListener(_onOrderControllerChanged);
    }
    if (!_shouldPollActiveOrders || !_isCurrentRoute) {
      _cancelActiveOrdersPollingTimer();
    } else if (_inFlightActiveOrdersRefresh == null) {
      _scheduleNextActiveOrdersPoll();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (_isAppResumed == resumed) {
      return;
    }
    _isAppResumed = resumed;
    if (!resumed) {
      _cancelActiveOrdersPollingTimer();
      return;
    }
    if (_shouldPollActiveOrders && _isCurrentRoute) {
      unawaited(_refreshActiveOrders(silent: true));
    }
  }

  @override
  void dispose() {
    widget.routeObserver?.unsubscribe(this);
    _subscribedRoute = null;
    WidgetsBinding.instance.removeObserver(this);
    _cancelActiveOrdersPollingTimer();
    widget.orderController.removeListener(_onOrderControllerChanged);
    if (_ownsAccountController) {
      _accountController.dispose();
    }
    super.dispose();
  }

  void _onOrderControllerChanged() {
    if (!mounted) {
      return;
    }
    if (!_shouldPollActiveOrders || !_isCurrentRoute) {
      _cancelActiveOrdersPollingTimer();
    } else if (_inFlightActiveOrdersRefresh == null &&
        (_activeOrdersPollingTimer == null ||
            !_activeOrdersPollingTimer!.isActive)) {
      _scheduleNextActiveOrdersPoll();
    }
  }

  void _cancelActiveOrdersPollingTimer() {
    _activeOrdersPollingTimer?.cancel();
    _activeOrdersPollingTimer = null;
  }

  void _scheduleNextActiveOrdersPoll() {
    _cancelActiveOrdersPollingTimer();
    if (!mounted || !_shouldPollActiveOrders || !_isCurrentRoute) {
      return;
    }
    _activeOrdersPollingTimer = Timer(
      widget.activeOrdersPollingInterval,
      _onActiveOrdersPollFired,
    );
  }

  void _onActiveOrdersPollFired() {
    _activeOrdersPollingTimer = null;
    if (!mounted || !_shouldPollActiveOrders || !_isCurrentRoute) {
      return;
    }
    unawaited(_refreshActiveOrders(silent: true));
  }

  Future<void> _refreshActiveOrders({bool silent = false}) {
    if (!mounted) {
      return Future<void>.value();
    }
    _cancelActiveOrdersPollingTimer();
    if (_inFlightActiveOrdersRefresh != null) {
      return _inFlightActiveOrdersRefresh!;
    }
    final future = _executeRefreshActiveOrders(silent: silent);
    _inFlightActiveOrdersRefresh = future;
    return future;
  }

  Future<void> _executeRefreshActiveOrders({required bool silent}) async {
    try {
      await widget.orderController.loadActiveOrders(
        forceRefresh: true,
        silent: silent,
      );
    } finally {
      _inFlightActiveOrdersRefresh = null;
      if (mounted) {
        _scheduleNextActiveOrdersPoll();
      } else {
        _cancelActiveOrdersPollingTimer();
      }
    }
  }

  Future<void> _handleRefreshOutletsAndOrders() async {
    await Future.wait<void>(<Future<void>>[
      widget.catalogController.loadOutletsAndCategories(forceRefresh: true),
      _refreshActiveOrders(silent: false),
    ]);
  }

  Future<void> _openProfileEditor() async {
    _accountController.clearFormFeedback();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditProfileScreen(
          authController: widget.authController,
          accountController: _accountController,
        ),
      ),
    );
  }

  void _onDestinationSelected(int index) {
    if (_selectedIndex != index) {
      setState(() {
        _selectedIndex = index;
      });
    }
    if (index == 1) {
      final silent = _hasLoadedStatusTab;
      _hasLoadedStatusTab = true;
      unawaited(
        Future.wait<void>(<Future<void>>[
          _refreshActiveOrders(silent: silent),
          widget.orderController.loadHistoryOrders(
            forceRefresh: true,
            silent: silent,
          ),
        ]),
      );
    }
  }

  Widget _buildStatusNavIcon({
    required IconData icon,
    required int activeCount,
    required ThemeData theme,
    required bool includeKey,
  }) {
    final colorScheme = theme.colorScheme;
    if (activeCount <= 0) {
      return Icon(icon);
    }
    return Badge(
      key: includeKey ? const Key('nav_status_badge') : null,
      backgroundColor: colorScheme.primary,
      textColor: colorScheme.onPrimary,
      label: Text(
        '$activeCount',
        style: KopiKitaTypography.tabular(
          theme.textTheme.bodySmall,
        ).copyWith(
          color: colorScheme.onPrimary,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
      child: Icon(icon),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ListenableBuilder(
      listenable: widget.orderController,
      builder: (context, _) {
        final activeOrderCount = widget.orderController.activeOrders.length;

        return Scaffold(
          key: const Key('main_shell_screen'),
          body: IndexedStack(
            index: _selectedIndex,
            children: <Widget>[
              OutletSelectionScreen(
                authController: widget.authController,
                catalogController: widget.catalogController,
                cartController: widget.cartController,
                orderController: widget.orderController,
                accountController: _accountController,
                isEmbeddedTab: true,
                onOpenAccountSettings: _openProfileEditor,
                onRefreshAll: _handleRefreshOutletsAndOrders,
              ),
              OrderHistoryScreen(
                authController: widget.authController,
                orderController: widget.orderController,
                isEmbeddedTab: true,
                enableAutoPolling: false,
                loadOnInit: false,
              ),
              SettingsHubScreen(
                authController: widget.authController,
                accountController: _accountController,
                isEmbeddedTab: true,
              ),
            ],
          ),
          bottomNavigationBar: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: colorScheme.outline),
              ),
            ),
            child: NavigationBar(
              key: const Key('main_bottom_navigation_bar'),
              selectedIndex: _selectedIndex,
              onDestinationSelected: _onDestinationSelected,
              destinations: <NavigationDestination>[
                const NavigationDestination(
                  key: Key('nav_tab_outlets'),
                  icon: Icon(LucideIcons.store),
                  selectedIcon: Icon(LucideIcons500.store),
                  label: 'Outlet & Menu',
                ),
                NavigationDestination(
                  key: const Key('nav_tab_status'),
                  icon: _buildStatusNavIcon(
                    icon: LucideIcons.receiptText,
                    activeCount: activeOrderCount,
                    theme: theme,
                    includeKey: _selectedIndex != 1,
                  ),
                  selectedIcon: _buildStatusNavIcon(
                    icon: LucideIcons500.receiptText,
                    activeCount: activeOrderCount,
                    theme: theme,
                    includeKey: _selectedIndex == 1,
                  ),
                  label: 'Status',
                ),
                const NavigationDestination(
                  key: Key('nav_tab_settings'),
                  icon: Icon(LucideIcons.settings),
                  selectedIcon: Icon(LucideIcons500.settings),
                  label: 'Pengaturan',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
