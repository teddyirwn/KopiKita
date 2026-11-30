import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../../../core/utils/rupiah_formatter.dart';
import '../../auth/controllers/auth_controller.dart';
import '../controllers/order_controller.dart';
import '../models/order_model.dart';
import '../widgets/order_status_badge.dart';
import 'order_ticket_screen.dart';

/// `[MOB-05]` Customer orders & history screen displaying Active (`MENUNGGU`,
/// `DIPROSES`, `SIAP_DIAMBIL`) and History (`SELESAI`, `DIBATALKAN`) tabs with
/// immutable checkout price snapshots (`BR-05`).
class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({
    super.key,
    required this.authController,
    required this.orderController,
    this.initialTabIndex = 0,
    this.pollingInterval = const Duration(seconds: 5),
    this.enableAutoPolling = true,
  });

  final AuthController authController;
  final OrderController orderController;
  final int initialTabIndex;
  final Duration pollingInterval;
  final bool enableAutoPolling;

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen>
    with WidgetsBindingObserver {
  Timer? _pollingTimer;
  Future<void>? _inFlightRefresh;
  bool _isAppResumed = true;

  bool get _isCurrentRoute =>
      mounted && (ModalRoute.of(context)?.isCurrent ?? true);

  bool get _shouldPoll =>
      widget.enableAutoPolling &&
      _isAppResumed &&
      widget.orderController.activeOrders.isNotEmpty;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.orderController.addListener(_onOrderControllerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_refreshAll(silent: false));
      }
    });
  }

  @override
  void didUpdateWidget(covariant OrderHistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.orderController != widget.orderController) {
      oldWidget.orderController.removeListener(_onOrderControllerChanged);
      widget.orderController.addListener(_onOrderControllerChanged);
    }
    if (!_shouldPoll || !_isCurrentRoute) {
      _cancelPollingTimer();
    } else if (_inFlightRefresh == null) {
      _scheduleNextPoll();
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
      _cancelPollingTimer();
      return;
    }
    if (_shouldPoll && _isCurrentRoute) {
      unawaited(_pollActiveOrders());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cancelPollingTimer();
    widget.orderController.removeListener(_onOrderControllerChanged);
    super.dispose();
  }

  void _onOrderControllerChanged() {
    if (!mounted) {
      return;
    }
    if (!_shouldPoll || !_isCurrentRoute) {
      _cancelPollingTimer();
    } else if (_inFlightRefresh == null &&
        (_pollingTimer == null || !_pollingTimer!.isActive)) {
      _scheduleNextPoll();
    }
  }

  void _cancelPollingTimer() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  void _scheduleNextPoll() {
    _cancelPollingTimer();
    if (!mounted || !_shouldPoll || !_isCurrentRoute) {
      return;
    }
    _pollingTimer = Timer(widget.pollingInterval, _onPollTimerFired);
  }

  void _onPollTimerFired() {
    _pollingTimer = null;
    if (!mounted || !_shouldPoll || !_isCurrentRoute) {
      return;
    }
    unawaited(_pollActiveOrders());
  }

  Future<void> _refreshAll({bool silent = false}) {
    if (!mounted) {
      return Future<void>.value();
    }
    _cancelPollingTimer();
    if (_inFlightRefresh != null) {
      return _inFlightRefresh!;
    }
    final future = _executeRefreshAll(silent: silent);
    _inFlightRefresh = future;
    return future;
  }

  Future<void> _executeRefreshAll({required bool silent}) async {
    try {
      await Future.wait<void>(<Future<void>>[
        widget.orderController.loadActiveOrders(
          forceRefresh: true,
          silent: silent,
        ),
        widget.orderController.loadHistoryOrders(
          forceRefresh: true,
          silent: silent,
        ),
      ]);
    } finally {
      _inFlightRefresh = null;
      if (mounted) {
        _scheduleNextPoll();
      } else {
        _cancelPollingTimer();
      }
    }
  }

  Future<void> _pollActiveOrders() {
    if (!mounted) {
      return Future<void>.value();
    }
    _cancelPollingTimer();
    if (_inFlightRefresh != null) {
      return _inFlightRefresh!;
    }
    final future = _executePollActiveOrders();
    _inFlightRefresh = future;
    return future;
  }

  Future<void> _executePollActiveOrders() async {
    try {
      await widget.orderController.loadActiveOrders(
        forceRefresh: true,
        silent: true,
      );
    } finally {
      _inFlightRefresh = null;
      if (mounted) {
        _scheduleNextPoll();
      } else {
        _cancelPollingTimer();
      }
    }
  }

  Future<void> _refreshActiveTab() {
    if (!mounted) {
      return Future<void>.value();
    }
    _cancelPollingTimer();
    if (_inFlightRefresh != null) {
      return _inFlightRefresh!;
    }
    final future = _executeRefreshActiveTab();
    _inFlightRefresh = future;
    return future;
  }

  Future<void> _executeRefreshActiveTab() async {
    try {
      await widget.orderController.loadActiveOrders(
        forceRefresh: true,
        silent: false,
      );
    } finally {
      _inFlightRefresh = null;
      if (mounted) {
        _scheduleNextPoll();
      } else {
        _cancelPollingTimer();
      }
    }
  }

  Future<void> _openOrderDetail(OrderModel order) async {
    _cancelPollingTimer();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: OrderTicketScreen.routeSettings(order.id),
        builder: (_) => OrderTicketScreen(
          authController: widget.authController,
          orderController: widget.orderController,
          order: order,
          refreshOnInit: true,
          backButtonLabel: 'Kembali ke Daftar Pesanan',
          backButtonIcon: PhosphorIconsRegular.receipt,
        ),
      ),
    );
    if (mounted) {
      unawaited(_refreshAll(silent: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        widget.authController,
        widget.orderController,
      ]),
      builder: (context, _) {
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        final isDark = theme.brightness == Brightness.dark;
        final platformBrightness = MediaQuery.platformBrightnessOf(context);
        final activeOrders = widget.orderController.activeOrders;
        final historyOrders = widget.orderController.historyOrders;

        return DefaultTabController(
          length: 2,
          initialIndex: widget.initialTabIndex.clamp(0, 1),
          child: Scaffold(
            key: const Key('order_history_screen'),
            appBar: AppBar(
              leading: IconButton(
                tooltip: 'Kembali',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(PhosphorIconsRegular.arrowLeft),
              ),
              title: const Text('Pesanan & Riwayat'),
              actions: <Widget>[
                IconButton(
                  key: const Key('order_history_refresh_button'),
                  tooltip: 'Segarkan daftar pesanan',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: () => unawaited(_refreshAll()),
                  icon: const Icon(PhosphorIconsRegular.arrowClockwise),
                ),
                IconButton(
                  tooltip: isDark
                      ? 'Beralih ke Mode Terang'
                      : 'Beralih ke Mode Gelap',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: () =>
                      widget.authController.toggleThemeMode(platformBrightness),
                  icon: Icon(
                    isDark
                        ? PhosphorIconsRegular.sun
                        : PhosphorIconsRegular.moon,
                  ),
                ),
                const SizedBox(width: 4),
              ],
              bottom: TabBar(
                labelColor: colorScheme.onSurface,
                unselectedLabelColor: colorScheme.onSurfaceVariant,
                indicatorColor: colorScheme.primary,
                indicatorWeight: 3,
                tabs: <Widget>[
                  Tab(
                    key: const Key('orders_tab_active'),
                    text: 'Aktif (${activeOrders.length})',
                  ),
                  Tab(
                    key: const Key('orders_tab_history'),
                    text: 'Riwayat (${historyOrders.length})',
                  ),
                ],
              ),
            ),
            body: SafeArea(
              child: TabBarView(
                children: <Widget>[
                  _OrdersListTab(
                    orders: activeOrders,
                    isLoading: widget.orderController.isLoadingActiveOrders,
                    errorMessage: widget.orderController.activeOrdersError,
                    emptyTitle: 'Belum ada pesanan aktif',
                    emptySubtitle:
                        'Pesanan pre-order yang sedang menunggu atau diracik akan tampil di sini.',
                    emptyIcon: PhosphorIconsRegular.coffee,
                    onRefresh: _refreshActiveTab,
                    onOrderTap: _openOrderDetail,
                  ),
                  _OrdersListTab(
                    orders: historyOrders,
                    isLoading: widget.orderController.isLoadingHistoryOrders,
                    errorMessage: widget.orderController.historyOrdersError,
                    emptyTitle: 'Belum ada riwayat pesanan',
                    emptySubtitle:
                        'Pesanan yang sudah selesai atau dibatalkan akan tersimpan dengan harga saat transaksi (BR-05).',
                    emptyIcon: PhosphorIconsRegular.receipt,
                    onRefresh: () => widget.orderController.loadHistoryOrders(
                      forceRefresh: true,
                    ),
                    onOrderTap: _openOrderDetail,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _OrdersListTab extends StatelessWidget {
  const _OrdersListTab({
    required this.orders,
    required this.isLoading,
    required this.errorMessage,
    required this.emptyTitle,
    required this.emptySubtitle,
    required this.emptyIcon,
    required this.onRefresh,
    required this.onOrderTap,
  });

  final List<OrderModel> orders;
  final bool isLoading;
  final String? errorMessage;
  final String emptyTitle;
  final String emptySubtitle;
  final IconData emptyIcon;
  final Future<void> Function() onRefresh;
  final ValueChanged<OrderModel> onOrderTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (isLoading && orders.isEmpty)
                  _LoadingOrdersCard(colorScheme: colorScheme)
                else if (errorMessage != null && orders.isEmpty)
                  _ErrorOrdersCard(
                    message: errorMessage!,
                    style: statusColors.dibatalkan,
                    onRetry: onRefresh,
                  )
                else if (orders.isEmpty)
                  _EmptyOrdersCard(
                    title: emptyTitle,
                    subtitle: emptySubtitle,
                    icon: emptyIcon,
                    onRefresh: onRefresh,
                  )
                else ...<Widget>[
                  if (errorMessage != null) ...<Widget>[
                    _ErrorOrdersCard(
                      message: errorMessage!,
                      style: statusColors.dibatalkan,
                      onRetry: onRefresh,
                    ),
                    const SizedBox(height: 12),
                  ],
                  for (int i = 0; i < orders.length; i++) ...<Widget>[
                    _OrderHistoryCard(
                      order: orders[i],
                      onTap: () => onOrderTap(orders[i]),
                    ),
                    if (i < orders.length - 1) const SizedBox(height: 12),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderHistoryCard extends StatelessWidget {
  const _OrderHistoryCard({
    required this.order,
    required this.onTap,
  });

  final OrderModel order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;

    return Semantics(
      button: true,
      label:
          'Pesanan ${order.pickupCode} di ${order.outlet.name}, status ${order.status.label}, total ${RupiahFormatter.format(order.totalAmount)}',
      child: Card(
        key: Key('order_history_card_${order.id}'),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        order.pickupCode,
                        style: KopiKitaTypography.pickupCode(
                          fontSize: 20,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OrderStatusBadge(status: order.status),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    ExcludeSemantics(
                      child: Icon(
                        PhosphorIconsRegular.storefront,
                        size: 14,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        order.outlet.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  order.formattedCreatedAtWib,
                  style: KopiKitaTypography.tabular(theme.textTheme.bodySmall),
                ),
                if (order.items.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 10),
                  const Divider(height: 1),
                  const SizedBox(height: 10),
                  for (int i = 0; i < order.items.length; i++) ...<Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${order.items[i].quantity}×',
                          style: KopiKitaTypography.tabular(
                            theme.textTheme.bodyMedium,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                order.items[i].menuNameSnapshot,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${RupiahFormatter.format(order.items[i].unitPriceSnapshot)} / porsi',
                                style: KopiKitaTypography.tabular(
                                  theme.textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          RupiahFormatter.format(order.items[i].subtotal),
                          style: KopiKitaTypography.tabular(
                            theme.textTheme.bodyMedium,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    if (i < order.items.length - 1) const SizedBox(height: 8),
                  ],
                ],
                if (order.cancelReason != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: statusColors.dibatalkan.background,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: statusColors.dibatalkan.border),
                    ),
                    child: Text(
                      'Alasan pembatalan: ${order.cancelReason}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: statusColors.dibatalkan.foreground,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Total (${order.totalQuantity} porsi)',
                        style: KopiKitaTypography.tabular(
                          theme.textTheme.bodyMedium,
                        ).copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      RupiahFormatter.format(order.totalAmount),
                      key: Key('order_history_total_${order.id}'),
                      style: KopiKitaTypography.tabular(
                        theme.textTheme.titleMedium,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 6),
                    ExcludeSemantics(
                      child: Icon(
                        PhosphorIconsRegular.arrowRight,
                        size: 16,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LoadingOrdersCard extends StatelessWidget {
  const _LoadingOrdersCard({required this.colorScheme});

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
            Text('Memuat daftar pesanan...', style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _ErrorOrdersCard extends StatelessWidget {
  const _ErrorOrdersCard({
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

class _EmptyOrdersCard extends StatelessWidget {
  const _EmptyOrdersCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onRefresh,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          children: <Widget>[
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: colorScheme.secondary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: colorScheme.secondary.withValues(alpha: 0.35),
                  width: 1.5,
                ),
              ),
              child: ExcludeSemantics(
                child: Icon(icon, size: 34, color: colorScheme.secondary),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: onRefresh,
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
