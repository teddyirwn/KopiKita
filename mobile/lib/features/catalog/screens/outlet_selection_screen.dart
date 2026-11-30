import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/kopikita_theme.dart';
import '../../../core/utils/rupiah_formatter.dart';
import '../../account/controllers/account_controller.dart';
import '../../account/data/account_repository.dart';
import '../../account/screens/account_settings_screen.dart';
import '../../account/widgets/user_avatar.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../auth/models/user_model.dart';
import '../../cart/controllers/cart_controller.dart';
import '../../cart/screens/cart_screen.dart';
import '../../cart/widgets/floating_cart_bar.dart';
import '../../orders/controllers/order_controller.dart';
import '../../orders/models/order_model.dart';
import '../../orders/screens/order_history_screen.dart';
import '../../orders/screens/order_ticket_screen.dart';
import '../../orders/widgets/order_status_badge.dart';
import '../controllers/catalog_controller.dart';
import '../models/outlet_model.dart';
import '../widgets/outlet_card.dart';
import 'menu_catalog_screen.dart';

/// `[MOB-02]` Primary customer landing screen displaying the 3 office outlets
/// with server-authoritative `BUKA`/`TUTUP` indicators (`BR-07`).
class OutletSelectionScreen extends StatefulWidget {
  const OutletSelectionScreen({
    super.key,
    required this.authController,
    required this.catalogController,
    required this.cartController,
    required this.orderController,
    this.accountController,
    this.activeOrdersPollingInterval = const Duration(seconds: 5),
    this.enableActiveOrdersAutoPolling = true,
  });

  final AuthController authController;
  final CatalogController catalogController;
  final CartController cartController;
  final OrderController orderController;
  final AccountController? accountController;
  final Duration activeOrdersPollingInterval;
  final bool enableActiveOrdersAutoPolling;

  @override
  State<OutletSelectionScreen> createState() => _OutletSelectionScreenState();
}

class _OutletSelectionScreenState extends State<OutletSelectionScreen>
    with WidgetsBindingObserver {
  Timer? _activeOrdersPollingTimer;
  Future<void>? _inFlightActiveOrdersRefresh;
  bool _isAppResumed = true;
  late final AccountController _accountController;
  late final bool _ownsAccountController;

  bool get _isCurrentRoute =>
      mounted && (ModalRoute.of(context)?.isCurrent ?? true);

  bool get _shouldPollActiveOrders =>
      widget.enableActiveOrdersAutoPolling &&
      _isAppResumed &&
      widget.orderController.activeOrders.isNotEmpty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
      if (mounted) {
        widget.catalogController.loadOutletsAndCategories();
        widget.orderController.loadActiveOrders();
      }
    });
  }

  @override
  void didUpdateWidget(covariant OutletSelectionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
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

  Future<void> _openOutletCatalog(OutletModel outlet) async {
    _cancelActiveOrdersPollingTimer();
    widget.catalogController.selectOutlet(outlet);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MenuCatalogScreen(
          authController: widget.authController,
          catalogController: widget.catalogController,
          cartController: widget.cartController,
          orderController: widget.orderController,
          onOpenAccountSettings: _openAccountSettings,
        ),
      ),
    );
    if (mounted) {
      _scheduleNextActiveOrdersPoll();
    }
  }

  Future<void> _openCartScreen() async {
    _cancelActiveOrdersPollingTimer();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CartScreen(
          authController: widget.authController,
          catalogController: widget.catalogController,
          cartController: widget.cartController,
          orderController: widget.orderController,
          openedFromHome: true,
          fallbackOutlet: widget.cartController.outlet ??
              widget.catalogController.selectedOutlet,
          onOpenAccountSettings: _openAccountSettings,
        ),
      ),
    );
    if (mounted) {
      _scheduleNextActiveOrdersPoll();
    }
  }

  Future<void> _openAccountSettings() async {
    _cancelActiveOrdersPollingTimer();
    _accountController.clearFormFeedback();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AccountSettingsScreen(
          authController: widget.authController,
          accountController: _accountController,
        ),
      ),
    );
    if (mounted) {
      _scheduleNextActiveOrdersPoll();
    }
  }

  Future<void> _openOrderTicket(OrderModel order) async {
    _cancelActiveOrdersPollingTimer();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: OrderTicketScreen.routeSettings(order.id),
        builder: (_) => OrderTicketScreen(
          authController: widget.authController,
          orderController: widget.orderController,
          order: order,
          refreshOnInit: true,
          backButtonLabel: 'Kembali ke Beranda',
          backButtonIcon: PhosphorIconsRegular.storefront,
        ),
      ),
    );
    if (mounted) {
      if (widget.orderController.activeOrders.isNotEmpty) {
        unawaited(_refreshActiveOrders(silent: true));
      } else {
        _cancelActiveOrdersPollingTimer();
      }
    }
  }

  Future<void> _openOrderHistory({int initialTabIndex = 0}) async {
    _cancelActiveOrdersPollingTimer();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderHistoryScreen(
          authController: widget.authController,
          orderController: widget.orderController,
          initialTabIndex: initialTabIndex,
        ),
      ),
    );
    if (mounted) {
      if (widget.orderController.activeOrders.isNotEmpty) {
        unawaited(_refreshActiveOrders(silent: true));
      } else {
        _cancelActiveOrdersPollingTimer();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;
    final isDark = theme.brightness == Brightness.dark;
    final platformBrightness = MediaQuery.platformBrightnessOf(context);

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        widget.authController,
        widget.catalogController,
        widget.cartController,
        widget.orderController,
      ]),
      builder: (context, _) {
        final user = widget.authController.currentUser;
        final outlets = widget.catalogController.outlets;
        final isLoading = widget.catalogController.isLoadingOutlets;
        final errorMessage = widget.catalogController.outletsError;
        final activeOrders = widget.orderController.activeOrders;

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: <Widget>[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: ExcludeSemantics(
                    child: Icon(
                      PhosphorIconsBold.coffee,
                      color: colorScheme.onPrimary,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                const Flexible(
                  child: Text(
                    'KopiKita',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              IconButton(
                key: const Key('outlet_screen_orders_button'),
                tooltip: 'Pesanan & Riwayat',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => _openOrderHistory(
                  initialTabIndex:
                      widget.orderController.activeOrders.isEmpty ? 1 : 0,
                ),
                icon: const Icon(PhosphorIconsRegular.receipt),
              ),
              IconButton(
                key: const Key('outlet_screen_cart_button'),
                tooltip: 'Keranjang belanja',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: _openCartScreen,
                icon: Badge(
                  isLabelVisible: widget.cartController.totalItemCount > 0,
                  backgroundColor: colorScheme.primary,
                  textColor: colorScheme.onPrimary,
                  label: Text(
                    '${widget.cartController.totalItemCount}',
                    style: KopiKitaTypography.tabular(
                      theme.textTheme.bodySmall,
                    ).copyWith(
                      color: colorScheme.onPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                  child: const Icon(PhosphorIconsRegular.shoppingBag),
                ),
              ),
              IconButton(
                tooltip: isDark
                    ? 'Beralih ke Mode Terang'
                    : 'Beralih ke Mode Gelap',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () =>
                    widget.authController.toggleThemeMode(platformBrightness),
                icon: Icon(
                  isDark ? PhosphorIconsRegular.sun : PhosphorIconsRegular.moon,
                ),
              ),
              IconButton(
                key: const Key('logout_button'),
                tooltip: 'Keluar',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: widget.authController.isLoading
                    ? null
                    : widget.authController.logout,
                icon: const Icon(PhosphorIconsRegular.signOut),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: SafeArea(
            child: user == null
                ? const SizedBox.shrink()
                : RefreshIndicator(
                    onRefresh: () => Future.wait<void>(<Future<void>>[
                      widget.catalogController.loadOutletsAndCategories(
                        forceRefresh: true,
                      ),
                      _refreshActiveOrders(silent: false),
                    ]),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 720),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  _CustomerWelcomeCard(
                                    user: user,
                                    appConfig: widget.authController.config,
                                    useMockApi:
                                        widget.authController.useMockApi,
                                    onOpenSettings: _openAccountSettings,
                                  ),
                                  if (activeOrders.isNotEmpty) ...<Widget>[
                                    const SizedBox(height: 16),
                                    _ActiveOrdersSection(
                                      orders: activeOrders,
                                      isRefreshing: widget
                                          .orderController.isLoadingActiveOrders,
                                      isAutoPolling:
                                          widget.enableActiveOrdersAutoPolling,
                                      pollingIntervalSeconds: widget
                                          .activeOrdersPollingInterval
                                          .inSeconds,
                                      onRefresh: () => unawaited(
                                        _refreshActiveOrders(silent: false),
                                      ),
                                      onViewHistory: () =>
                                          _openOrderHistory(initialTabIndex: 1),
                                      onOrderTap: _openOrderTicket,
                                    ),
                                  ],
                                  const SizedBox(height: 20),
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          'Pilih Outlet KopiKita',
                                          style: theme.textTheme.headlineSmall,
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color:
                                              statusColors.diproses.background,
                                          borderRadius: BorderRadius.circular(
                                            9999,
                                          ),
                                          border: Border.all(
                                            color: statusColors.diproses.border,
                                          ),
                                        ),
                                        child: Text(
                                          '${outlets.length} Outlet',
                                          style: KopiKitaTypography.tabular(
                                            theme.textTheme.bodySmall,
                                          ).copyWith(
                                            color: statusColors
                                                .diproses.foreground,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Pilih outlet perkantoran tujuan pengambilan pre-order Anda.',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  if (isLoading && outlets.isEmpty)
                                    _LoadingOutletsCard(
                                      colorScheme: colorScheme,
                                    )
                                  else if (errorMessage != null &&
                                      outlets.isEmpty)
                                    _ErrorOutletsCard(
                                      message: errorMessage,
                                      style: statusColors.dibatalkan,
                                      onRetry: () => widget.catalogController
                                          .loadOutletsAndCategories(
                                        forceRefresh: true,
                                      ),
                                    )
                                  else if (outlets.isEmpty)
                                    _EmptyOutletsCard(
                                      onRetry: () => widget.catalogController
                                          .loadOutletsAndCategories(
                                        forceRefresh: true,
                                      ),
                                    )
                                  else ...<Widget>[
                                    if (errorMessage != null) ...<Widget>[
                                      _ErrorOutletsCard(
                                        message: errorMessage,
                                        style: statusColors.dibatalkan,
                                        onRetry: () => widget.catalogController
                                            .loadOutletsAndCategories(
                                          forceRefresh: true,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                    ],
                                    for (int i = 0;
                                        i < outlets.length;
                                        i++) ...<Widget>[
                                      OutletCard(
                                        outlet: outlets[i],
                                        isSelected: widget.catalogController
                                                .selectedOutlet?.id ==
                                            outlets[i].id,
                                        onTap: () =>
                                            _openOutletCatalog(outlets[i]),
                                      ),
                                      if (i < outlets.length - 1)
                                        const SizedBox(height: 12),
                                    ],
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
          bottomNavigationBar: widget.cartController.isNotEmpty &&
                  widget.cartController.outlet != null
              ? FloatingCartBar(
                  outlet: widget.cartController.outlet!,
                  totalItemCount: widget.cartController.totalItemCount,
                  totalAmount: widget.cartController.totalAmount,
                  onTap: _openCartScreen,
                )
              : null,
        );
      },
    );
  }
}

class _ActiveOrdersSection extends StatelessWidget {
  const _ActiveOrdersSection({
    required this.orders,
    required this.isRefreshing,
    required this.isAutoPolling,
    required this.pollingIntervalSeconds,
    required this.onRefresh,
    required this.onViewHistory,
    required this.onOrderTap,
  });

  final List<OrderModel> orders;
  final bool isRefreshing;
  final bool isAutoPolling;
  final int pollingIntervalSeconds;
  final VoidCallback onRefresh;
  final VoidCallback onViewHistory;
  final ValueChanged<OrderModel> onOrderTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;

    return Column(
      key: const Key('active_orders_section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Pesanan Aktif',
                    style: theme.textTheme.titleLarge,
                  ),
                  if (isAutoPolling)
                    Text(
                      'Diperbarui otomatis setiap $pollingIntervalSeconds detik',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            Container(
              key: const Key('active_orders_count_badge'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: statusColors.menunggu.background,
                borderRadius: BorderRadius.circular(9999),
                border: Border.all(color: statusColors.menunggu.border),
              ),
              child: Text(
                '${orders.length} Aktif',
                style: KopiKitaTypography.tabular(
                  theme.textTheme.bodySmall,
                ).copyWith(
                  color: statusColors.menunggu.foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 4),
            TextButton(
              key: const Key('active_orders_history_button'),
              onPressed: onViewHistory,
              child: const Text('Riwayat'),
            ),
            IconButton(
              key: const Key('refresh_active_orders_button'),
              tooltip: 'Segarkan pesanan aktif',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: isRefreshing ? null : onRefresh,
              icon: isRefreshing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(PhosphorIconsRegular.arrowClockwise, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (int i = 0; i < orders.length; i++) ...<Widget>[
          _ActiveOrderShortcutCard(
            order: orders[i],
            inkWellKey: i == 0
                ? const Key('active_order_shortcut_card')
                : Key('active_order_tap_${orders[i].id}'),
            onTap: () => onOrderTap(orders[i]),
          ),
          if (i < orders.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _ActiveOrderShortcutCard extends StatelessWidget {
  const _ActiveOrderShortcutCard({
    required this.order,
    required this.inkWellKey,
    required this.onTap,
  });

  final OrderModel order;
  final Key inkWellKey;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Semantics(
      button: true,
      label:
          'Buka tiket pesanan ${order.pickupCode}, status ${order.status.label}',
      child: Card(
        key: Key('active_order_card_${order.id}'),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: inkWellKey,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: KopiKitaColors.ticketBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: KopiKitaColors.ticketBorder),
                    ),
                    child: const ExcludeSemantics(
                      child: Icon(
                        PhosphorIconsRegular.ticket,
                        color: KopiKitaColors.mangoTango,
                        size: 22,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                order.pickupCode,
                                style: KopiKitaTypography.pickupCode(
                                  fontSize: 18,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OrderStatusBadge(status: order.status),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          order.outlet.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${order.totalQuantity} porsi • ${RupiahFormatter.format(order.totalAmount)}',
                          style: KopiKitaTypography.tabular(
                            theme.textTheme.bodySmall,
                          ).copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          order.formattedCreatedAtWib,
                          style: KopiKitaTypography.tabular(
                            theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ExcludeSemantics(
                    child: Icon(
                      PhosphorIconsRegular.arrowRight,
                      size: 18,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CustomerWelcomeCard extends StatelessWidget {
  const _CustomerWelcomeCard({
    required this.user,
    required this.appConfig,
    required this.useMockApi,
    required this.onOpenSettings,
  });

  final UserModel user;
  final AppConfig appConfig;
  final bool useMockApi;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;
    final modeStyle =
        useMockApi ? statusColors.diproses : statusColors.siapDiambil;

    return Card(
      color: colorScheme.surfaceContainerHighest,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('open_account_settings_button'),
        onTap: onOpenSettings,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  UserAvatar(
                    key: const Key('home_user_avatar'),
                    user: user,
                    appConfig: appConfig,
                    size: 48,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          user.name,
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user.email,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: modeStyle.background,
                      borderRadius: BorderRadius.circular(9999),
                      border: Border.all(color: modeStyle.border),
                    ),
                    child: Text(
                      useMockApi ? 'Mock API' : 'Live API',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: modeStyle.foreground,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: <Widget>[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            ExcludeSemantics(
                              child: Icon(
                                PhosphorIconsRegular.phone,
                                size: 15,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                user.phoneNumber ?? '-',
                                style: KopiKitaTypography.tabular(
                                  theme.textTheme.bodySmall,
                                ).copyWith(
                                  color: colorScheme.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            ExcludeSemantics(
                              child: Icon(
                                PhosphorIconsRegular.clock,
                                size: 15,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Pre-Order 07.00–17.00 WIB',
                                style: KopiKitaTypography.tabular(
                                  theme.textTheme.bodySmall,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      ExcludeSemantics(
                        child: Icon(
                          PhosphorIconsRegular.gearSix,
                          size: 16,
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Pengaturan',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadingOutletsCard extends StatelessWidget {
  const _LoadingOutletsCard({required this.colorScheme});

  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
        child: Column(
          children: <Widget>[
            CircularProgressIndicator(color: colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              'Memuat daftar outlet...',
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorOutletsCard extends StatelessWidget {
  const _ErrorOutletsCard({
    required this.message,
    required this.style,
    required this.onRetry,
  });

  final String message;
  final KopiKitaStatusStyle style;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: style.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: style.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                ExcludeSemantics(
                  child: Icon(
                    PhosphorIconsRegular.warningCircle,
                    color: style.foreground,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    message,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: style.foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              key: const Key('retry_outlets_button'),
              onPressed: onRetry,
              icon: const ExcludeSemantics(
                child: Icon(PhosphorIconsRegular.arrowClockwise, size: 18),
              ),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyOutletsCard extends StatelessWidget {
  const _EmptyOutletsCard({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: <Widget>[
            ExcludeSemantics(
              child: Icon(
                PhosphorIconsRegular.storefront,
                size: 36,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Belum ada outlet aktif tersedia.',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const ExcludeSemantics(
                child: Icon(PhosphorIconsRegular.arrowClockwise, size: 18),
              ),
              label: const Text('Muat Ulang'),
            ),
          ],
        ),
      ),
    );
  }
}
