import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../../../core/utils/rupiah_formatter.dart';
import '../../auth/controllers/auth_controller.dart';
import '../controllers/order_controller.dart';
import '../models/order_item_model.dart';
import '../models/order_model.dart';
import '../models/order_status.dart';
import '../widgets/cancel_order_dialog.dart';
import '../widgets/order_status_stepper.dart';
import '../widgets/pickup_ticket_card.dart';

/// `[MOB-04]` & `[MOB-05]` Active pre-order ticket and live status tracking
/// screen displaying the dark 6-character pickup code card (`DESIGN.md` §6.2),
/// 4-stage visual stepper with 5–10s auto-polling (`FR-M06`), immutable
/// snapshot items (`BR-05`), and `MENUNGGU`-only customer cancellation (`BR-01`).
class OrderTicketScreen extends StatefulWidget {
  const OrderTicketScreen({
    super.key,
    required this.authController,
    required this.order,
    this.orderController,
    this.pollingInterval = const Duration(seconds: 7),
    this.enableAutoPolling = true,
    this.showOrderCreatedBanner = false,
    this.onCancelPressed,
    this.onBackToCatalog,
    this.backButtonLabel = 'Kembali ke Katalog',
    this.backButtonIcon = PhosphorIconsRegular.coffee,
  });

  final AuthController authController;
  final OrderModel order;
  final OrderController? orderController;
  final Duration pollingInterval;
  final bool enableAutoPolling;
  final bool showOrderCreatedBanner;
  final VoidCallback? onCancelPressed;
  final VoidCallback? onBackToCatalog;
  final String backButtonLabel;
  final IconData backButtonIcon;

  @override
  State<OrderTicketScreen> createState() => _OrderTicketScreenState();
}

class _OrderTicketScreenState extends State<OrderTicketScreen> {
  late OrderModel _currentOrder;
  Timer? _pollingTimer;
  bool _isRefreshing = false;
  String? _feedbackMessage;
  bool _feedbackIsError = false;

  bool get _isPollingActive =>
      widget.enableAutoPolling &&
      widget.orderController != null &&
      _currentOrder.status.isActive;

  @override
  void initState() {
    super.initState();
    _currentOrder =
        widget.orderController?.findOrderById(widget.order.id) ?? widget.order;
    widget.orderController?.addListener(_syncOrderFromController);
    _syncPollingTimer();
  }

  @override
  void didUpdateWidget(covariant OrderTicketScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.orderController != widget.orderController) {
      oldWidget.orderController?.removeListener(_syncOrderFromController);
      widget.orderController?.addListener(_syncOrderFromController);
    }
    if (oldWidget.order.id != widget.order.id) {
      _currentOrder =
          widget.orderController?.findOrderById(widget.order.id) ??
              widget.order;
      _feedbackMessage = null;
    }
    _syncPollingTimer();
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
    widget.orderController?.removeListener(_syncOrderFromController);
    super.dispose();
  }

  void _syncOrderFromController() {
    if (!mounted) {
      return;
    }
    final latest = widget.orderController?.findOrderById(_currentOrder.id);
    if (latest != null && latest != _currentOrder) {
      setState(() {
        _currentOrder = latest;
      });
      _syncPollingTimer();
    }
  }

  void _syncPollingTimer() {
    if (!_isPollingActive) {
      _pollingTimer?.cancel();
      _pollingTimer = null;
      return;
    }
    if (_pollingTimer != null && _pollingTimer!.isActive) {
      return;
    }
    _pollingTimer = Timer.periodic(widget.pollingInterval, (_) {
      if (mounted && _isPollingActive && !_isRefreshing) {
        _refreshOrderDetail();
      }
    });
  }

  Future<void> _refreshOrderDetail() async {
    final controller = widget.orderController;
    if (controller == null || _isRefreshing || !mounted) {
      return;
    }

    setState(() {
      _isRefreshing = true;
    });

    try {
      final refreshed = await controller.fetchOrderDetail(_currentOrder.id);
      if (!mounted) {
        return;
      }
      if (refreshed != null) {
        setState(() {
          _currentOrder = refreshed;
        });
        _syncPollingTimer();
      }
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  Future<void> _handleCancelOrder() async {
    if (widget.onCancelPressed != null) {
      widget.onCancelPressed!();
      return;
    }

    final controller = widget.orderController;
    if (controller == null || !_currentOrder.status.canCustomerCancel) {
      return;
    }

    final reason = await showCancelOrderDialog(
      context,
      pickupCode: _currentOrder.pickupCode,
    );
    if (reason == null || !mounted) {
      return;
    }

    final result = await controller.cancelOrder(
      orderId: _currentOrder.id,
      cancelReason: reason,
    );
    if (!mounted) {
      return;
    }

    setState(() {
      if (result.order != null) {
        _currentOrder = result.order!;
      }
      _feedbackMessage = result.message;
      _feedbackIsError = !result.isSuccess;
    });
    _syncPollingTimer();
  }

  @override
  Widget build(BuildContext context) {
    final listenables = <Listenable>[
      widget.authController,
      if (widget.orderController != null) widget.orderController!,
    ];

    return ListenableBuilder(
      listenable: Listenable.merge(listenables),
      builder: (context, _) {
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        final statusColors = theme.extension<KopiKitaStatusColors>()!;
        final isDark = theme.brightness == Brightness.dark;
        final platformBrightness = MediaQuery.platformBrightnessOf(context);
        final order = widget.orderController?.findOrderById(_currentOrder.id) ??
            _currentOrder;
        final isCancelling =
            widget.orderController?.isCancellingOrder(order.id) ?? false;
        final canShowCancelButton = order.status.canCustomerCancel &&
            (widget.onCancelPressed != null || widget.orderController != null);

        return Scaffold(
          key: const Key('order_ticket_screen'),
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Kembali',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(PhosphorIconsRegular.arrowLeft),
            ),
            title: const Text('Tiket Pesanan'),
            actions: <Widget>[
              if (widget.orderController != null)
                IconButton(
                  key: const Key('order_ticket_refresh_button'),
                  tooltip: 'Segarkan status pesanan',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: _isRefreshing ? null : _refreshOrderDetail,
                  icon: _isRefreshing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(PhosphorIconsRegular.arrowClockwise),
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
              const SizedBox(width: 4),
            ],
          ),
          body: SafeArea(
            child: RefreshIndicator(
              onRefresh: _refreshOrderDetail,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if (widget.showOrderCreatedBanner &&
                            order.status == OrderStatus.menunggu) ...<Widget>[
                          _OrderCreatedBanner(style: statusColors.siapDiambil),
                          const SizedBox(height: 14),
                        ],
                        if (_feedbackMessage != null) ...<Widget>[
                          _OrderFeedbackBanner(
                            message: _feedbackMessage!,
                            style: _feedbackIsError
                                ? statusColors.dibatalkan
                                : statusColors.selesai,
                            isError: _feedbackIsError,
                            onDismiss: () {
                              setState(() {
                                _feedbackMessage = null;
                              });
                            },
                          ),
                          const SizedBox(height: 14),
                        ],
                        PickupTicketCard(order: order),
                        const SizedBox(height: 14),
                        OrderStatusStepper(
                          order: order,
                          isAutoPolling: _isPollingActive,
                          isRefreshing: _isRefreshing,
                        ),
                        const SizedBox(height: 14),
                        _TicketOutletCard(outlet: order.outlet),
                        const SizedBox(height: 14),
                        _TicketItemsSummaryCard(
                          order: order,
                          colorScheme: colorScheme,
                        ),
                        if (canShowCancelButton) ...<Widget>[
                          const SizedBox(height: 14),
                          OutlinedButton.icon(
                            key: const Key('order_ticket_cancel_button'),
                            onPressed: isCancelling ? null : _handleCancelOrder,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(double.infinity, 48),
                              foregroundColor:
                                  statusColors.dibatalkan.foreground,
                              side: BorderSide(
                                color: statusColors.dibatalkan.border,
                              ),
                            ),
                            icon: isCancelling
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: statusColors.dibatalkan.foreground,
                                    ),
                                  )
                                : const ExcludeSemantics(
                                    child: Icon(
                                      PhosphorIconsRegular.xCircle,
                                      size: 18,
                                    ),
                                  ),
                            label: Text(
                              isCancelling
                                  ? 'Membatalkan Pesanan...'
                                  : 'Batalkan Pesanan',
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          key: const Key('order_ticket_back_to_catalog_button'),
                          onPressed: widget.onBackToCatalog ??
                              () => Navigator.of(context).pop(),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(double.infinity, 48),
                          ),
                          icon: ExcludeSemantics(
                            child: Icon(widget.backButtonIcon, size: 18),
                          ),
                          label: Text(widget.backButtonLabel),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _OrderCreatedBanner extends StatelessWidget {
  const _OrderCreatedBanner({required this.style});

  final KopiKitaStatusStyle style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      key: const Key('order_created_success_banner'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: style.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ExcludeSemantics(
            child: Icon(
              PhosphorIconsRegular.checkCircle,
              size: 20,
              color: style.foreground,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Pesanan pre-order berhasil dibuat!',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: style.foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Simpan kode pengambilan di bawah ini dan bayar langsung di kasir saat pesanan siap.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: style.foreground,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderFeedbackBanner extends StatelessWidget {
  const _OrderFeedbackBanner({
    required this.message,
    required this.style,
    required this.isError,
    required this.onDismiss,
  });

  final String message;
  final KopiKitaStatusStyle style;
  final bool isError;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      key: const Key('order_ticket_feedback_banner'),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: style.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          ExcludeSemantics(
            child: Icon(
              isError
                  ? PhosphorIconsRegular.warningCircle
                  : PhosphorIconsRegular.info,
              size: 20,
              color: style.foreground,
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
          IconButton(
            tooltip: 'Tutup pesan',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: onDismiss,
            icon: Icon(
              PhosphorIconsRegular.xCircle,
              size: 18,
              color: style.foreground,
            ),
          ),
        ],
      ),
    );
  }
}

class _TicketOutletCard extends StatelessWidget {
  const _TicketOutletCard({required this.outlet});

  final OrderOutletSummary outlet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final subtitle = outlet.locationDetail.isNotEmpty
        ? '${outlet.code} • ${outlet.locationDetail}'
        : outlet.code;

    return Card(
      color: colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colorScheme.outline),
              ),
              child: ExcludeSemantics(
                child: Icon(
                  PhosphorIconsRegular.storefront,
                  color: colorScheme.onSurface,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Lokasi Pengambilan',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    outlet.name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(subtitle, style: theme.textTheme.bodySmall),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TicketItemsSummaryCard extends StatelessWidget {
  const _TicketItemsSummaryCard({
    required this.order,
    required this.colorScheme,
  });

  final OrderModel order;
  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Rincian Pesanan',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${order.totalQuantity} porsi',
                  style: KopiKitaTypography.tabular(theme.textTheme.bodySmall)
                      .copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),
            for (int i = 0; i < order.items.length; i++) ...<Widget>[
              _TicketItemRow(item: order.items[i]),
              if (i < order.items.length - 1) const SizedBox(height: 10),
            ],
            if (order.customerNote != null) ...<Widget>[
              const SizedBox(height: 14),
              Container(
                key: const Key('order_ticket_customer_note'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorScheme.outline),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    ExcludeSemantics(
                      child: Icon(
                        PhosphorIconsRegular.notePencil,
                        size: 16,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Catatan untuk Barista',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            order.customerNote!,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Metode Pembayaran',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(
                  'Bayar di Outlet',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Total Pembayaran',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  RupiahFormatter.format(order.totalAmount),
                  key: const Key('order_ticket_total_amount'),
                  style: KopiKitaTypography.tabular(theme.textTheme.titleLarge)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TicketItemRow extends StatelessWidget {
  const _TicketItemRow({required this.item});

  final OrderItemModel item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '${item.quantity}×',
          style: KopiKitaTypography.tabular(theme.textTheme.bodyMedium)
              .copyWith(
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                item.menuNameSnapshot,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '${RupiahFormatter.format(item.unitPriceSnapshot)} / porsi',
                style: KopiKitaTypography.tabular(theme.textTheme.bodySmall),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          RupiahFormatter.format(item.subtotal),
          style: KopiKitaTypography.tabular(theme.textTheme.bodyMedium)
              .copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
