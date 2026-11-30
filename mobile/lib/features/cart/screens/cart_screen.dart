import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../../../core/utils/rupiah_formatter.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../catalog/controllers/catalog_controller.dart';
import '../../catalog/models/outlet_model.dart';
import '../../catalog/widgets/outlet_closed_banner.dart';
import '../../catalog/widgets/outlet_status_badge.dart';
import '../../orders/controllers/order_controller.dart';
import '../../orders/screens/order_ticket_screen.dart';
import '../controllers/cart_controller.dart';
import '../models/cart_item_model.dart';
import '../widgets/checkout_error_banner.dart';
import '../widgets/quantity_stepper.dart';

/// `[MOB-03]` & `[MOB-04]` Shopping cart screen enforcing single-outlet scope,
/// `BR-03` max 5 portions per menu, optional `customer_note`, `BR-07`
/// closed-outlet banner, and `POST /orders` checkout submission.
class CartScreen extends StatefulWidget {
  const CartScreen({
    super.key,
    required this.authController,
    required this.catalogController,
    required this.cartController,
    required this.orderController,
    this.fallbackOutlet,
    this.openedFromHome = false,
    this.onCheckoutPressed,
    this.onOpenAccountSettings,
  });

  final AuthController authController;
  final CatalogController catalogController;
  final CartController cartController;
  final OrderController orderController;
  final OutletModel? fallbackOutlet;
  final bool openedFromHome;
  final VoidCallback? onCheckoutPressed;
  final VoidCallback? onOpenAccountSettings;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController(
      text: widget.cartController.customerNote,
    );
    widget.cartController.addListener(_syncNoteController);
  }

  @override
  void dispose() {
    widget.cartController.removeListener(_syncNoteController);
    widget.orderController.clearCheckoutError(notify: false);
    _noteController.dispose();
    super.dispose();
  }

  void _syncNoteController() {
    final controllerNote = widget.cartController.customerNote;
    if (_noteController.text != controllerNote) {
      _noteController.value = TextEditingValue(
        text: controllerNote,
        selection: TextSelection.collapsed(offset: controllerNote.length),
      );
    }
  }

  void _showMaxLimitFeedback() {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      const SnackBar(
        content: Text(
          '${CartController.maxQuantityFeedbackMessage} dalam satu pesanan.',
        ),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _handleIncrementItem(CartItemModel item) {
    widget.orderController.clearCheckoutError();
    final status = widget.cartController.incrementItem(item.menu.id);
    if (status == CartAddStatus.reachedMaxLimit ||
        status == CartAddStatus.alreadyAtMaxLimit) {
      _showMaxLimitFeedback();
    }
  }

  Future<void> _refreshCart() async {
    final cartOutlet = widget.cartController.outlet;
    final needsDedicatedCartFetch = cartOutlet != null &&
        (widget.catalogController.selectedOutlet?.id != cartOutlet.id ||
            widget.catalogController.hasActiveFilters);

    await Future.wait<void>(<Future<void>>[
      widget.catalogController.refreshCatalog(),
      if (needsDedicatedCartFetch)
        widget.catalogController.fetchMenusForOutlet(cartOutlet.id).then((
          fresh,
        ) {
          if (fresh != null && mounted) {
            widget.cartController.syncOutlet(fresh.outlet);
            widget.cartController.syncMenusForOutlet(
              outletId: cartOutlet.id,
              menus: fresh.menus,
              markMissingAsUnavailable: true,
            );
          }
        }),
    ]);

    if (cartOutlet != null &&
        !needsDedicatedCartFetch &&
        mounted &&
        widget.catalogController.menusError == null &&
        !widget.catalogController.hasActiveFilters) {
      widget.cartController.syncMenusForOutlet(
        outletId: cartOutlet.id,
        menus: widget.catalogController.menus,
        markMissingAsUnavailable: true,
      );
    }
  }

  Future<void> _confirmClearCart() async {
    final shouldClear = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('cart_clear_confirm_dialog'),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('Kosongkan Keranjang?'),
          content: const Text(
            'Semua menu dan catatan di keranjang belanja Anda akan dihapus.',
          ),
          actions: <Widget>[
            OutlinedButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              key: const Key('cart_clear_confirm_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Kosongkan'),
            ),
          ],
        );
      },
    );

    if (shouldClear == true && mounted) {
      widget.orderController.clearCheckoutError();
      widget.cartController.clear();
    }
  }

  Future<void> _handleCheckout() async {
    if (widget.orderController.isSubmitting ||
        !widget.cartController.canCheckout) {
      return;
    }
    if (widget.onCheckoutPressed != null) {
      widget.onCheckoutPressed!();
      return;
    }

    final createdOrder = await widget.orderController.submitCheckout(
      cartController: widget.cartController,
      catalogController: widget.catalogController,
    );
    if (createdOrder != null && mounted) {
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          settings: OrderTicketScreen.routeSettings(createdOrder.id),
          builder: (_) => OrderTicketScreen(
            authController: widget.authController,
            orderController: widget.orderController,
            order: createdOrder,
            showOrderCreatedBanner: true,
            backButtonLabel: widget.openedFromHome
                ? 'Kembali ke Beranda'
                : 'Kembali ke Katalog',
            backButtonIcon: widget.openedFromHome
                ? PhosphorIconsRegular.storefront
                : PhosphorIconsRegular.coffee,
          ),
        ),
      );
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
        final cart = widget.cartController;
        final rawFallback =
            widget.fallbackOutlet ?? widget.catalogController.selectedOutlet;
        final freshFallback = rawFallback == null
            ? null
            : widget.catalogController.outlets
                    .where((candidate) => candidate.id == rawFallback.id)
                    .firstOrNull ??
                rawFallback;
        final displayOutlet = cart.outlet ?? freshFallback;
        final isOutletOpen = displayOutlet?.isOpenNow ?? true;
        final operatingHours =
            displayOutlet?.formattedOperatingHours ?? '07.00–17.00 WIB';

        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Kembali',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(PhosphorIconsRegular.arrowLeft),
            ),
            title: const Text('Keranjang Belanja'),
            actions: <Widget>[
              if (cart.isNotEmpty)
                IconButton(
                  key: const Key('cart_clear_button'),
                  tooltip: 'Kosongkan keranjang',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: widget.orderController.isSubmitting
                      ? null
                      : _confirmClearCart,
                  icon: const Icon(PhosphorIconsRegular.trash),
                ),
              IconButton(
                tooltip:
                    isDark ? 'Beralih ke Mode Terang' : 'Beralih ke Mode Gelap',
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
              onRefresh: _refreshCart,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: cart.isEmpty
                        ? _buildEmptyState(
                            context,
                            displayOutlet: displayOutlet,
                            isOutletOpen: isOutletOpen,
                            operatingHours: operatingHours,
                          )
                        : _buildCartContent(
                            context,
                            cart: cart,
                            displayOutlet: displayOutlet,
                            isOutletOpen: isOutletOpen,
                            operatingHours: operatingHours,
                            colorScheme: colorScheme,
                            statusColors: statusColors,
                          ),
                  ),
                ),
              ),
            ),
          ),
          bottomNavigationBar: cart.isNotEmpty
              ? _CartCheckoutBar(
                  totalItemCount: cart.totalItemCount,
                  totalAmount: cart.totalAmount,
                  canCheckout: cart.canCheckout,
                  isSubmitting: widget.orderController.isSubmitting,
                  isOutletOpen: isOutletOpen,
                  hasUnavailableItems: cart.hasUnavailableItems,
                  operatingHours: operatingHours,
                  onCheckoutPressed: _handleCheckout,
                )
              : null,
        );
      },
    );
  }

  Widget _buildEmptyState(
    BuildContext context, {
    required OutletModel? displayOutlet,
    required bool isOutletOpen,
    required String operatingHours,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (displayOutlet != null && !isOutletOpen) ...<Widget>[
          OutletClosedBanner(
            key: const Key('cart_outlet_closed_banner'),
            operatingHours: operatingHours,
            subtitle: 'Pre-order dibuka pukul $operatingHours.',
          ),
          const SizedBox(height: 16),
        ],
        Card(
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
                    child: Icon(
                      PhosphorIconsRegular.shoppingBagOpen,
                      size: 36,
                      color: colorScheme.secondary,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Keranjang masih kosong',
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Pilih menu favorit Anda dari katalog outlet untuk mulai memesan pre-order.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  key: const Key('cart_back_to_catalog_button'),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const ExcludeSemantics(
                    child: Icon(PhosphorIconsRegular.coffee, size: 18),
                  ),
                  label: const Text('Lihat Katalog Menu'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCartContent(
    BuildContext context, {
    required CartController cart,
    required OutletModel? displayOutlet,
    required bool isOutletOpen,
    required String operatingHours,
    required ColorScheme colorScheme,
    required KopiKitaStatusColors statusColors,
  }) {
    final theme = Theme.of(context);
    final note = cart.customerNote;
    final checkoutError = widget.orderController.lastCheckoutError;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (checkoutError != null) ...<Widget>[
          CheckoutErrorBanner(
            error: checkoutError,
            onDismiss: widget.orderController.clearCheckoutError,
            onRetry: checkoutError.isRetryable ? _handleCheckout : null,
            onOpenAccountSettings: widget.onOpenAccountSettings,
          ),
          const SizedBox(height: 12),
        ],
        if (!isOutletOpen) ...<Widget>[
          OutletClosedBanner(
            key: const Key('cart_outlet_closed_banner'),
            operatingHours: operatingHours,
            subtitle:
                'Pre-order dibuka pukul $operatingHours. Checkout dinonaktifkan hingga outlet buka kembali.',
          ),
          const SizedBox(height: 12),
        ],
        if (cart.hasUnavailableItems) ...<Widget>[
          _UnavailableItemsWarningCard(
            unavailableNames:
                cart.unavailableItems.map((e) => e.menu.name).toList(),
            style: statusColors.dibatalkan,
            onRemoveUnavailable: () {
              widget.orderController.clearCheckoutError();
              cart.removeUnavailableItems();
            },
          ),
          const SizedBox(height: 12),
        ],
        if (displayOutlet != null) ...<Widget>[
          _CartOutletCard(outlet: displayOutlet),
          const SizedBox(height: 16),
        ],
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Daftar Menu',
                style: theme.textTheme.titleLarge,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: statusColors.menunggu.background,
                borderRadius: BorderRadius.circular(9999),
                border: Border.all(color: statusColors.menunggu.border),
              ),
              child: Text(
                'Maks. 5 porsi/menu',
                style: KopiKitaTypography.tabular(theme.textTheme.bodySmall)
                    .copyWith(
                  color: statusColors.menunggu.foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (int i = 0; i < cart.items.length; i++) ...<Widget>[
          _CartItemCard(
            item: cart.items[i],
            isOutletOpen: isOutletOpen,
            isViolated:
                checkoutError?.violatedMenuIds.contains(cart.items[i].menu.id) ??
                    false,
            resolvedImageUrl: widget.authController.config.resolveMediaUrl(
              cart.items[i].menu.imageUrl,
            ),
            onDecrement: () {
              widget.orderController.clearCheckoutError();
              cart.decrementItem(cart.items[i].menu.id);
            },
            onIncrement: () => _handleIncrementItem(cart.items[i]),
            onMaxLimitTap: _showMaxLimitFeedback,
            onRemove: () {
              widget.orderController.clearCheckoutError();
              cart.removeItem(cart.items[i].menu.id);
            },
          ),
          if (i < cart.items.length - 1) const SizedBox(height: 12),
        ],
        const SizedBox(height: 16),
        _CustomerNoteCard(
          noteController: _noteController,
          noteLength: note.length,
          onChanged: (value) {
            widget.orderController.clearCheckoutError();
            cart.setCustomerNote(value);
          },
          onClear: () {
            widget.orderController.clearCheckoutError();
            _noteController.clear();
            cart.setCustomerNote('');
          },
        ),
        const SizedBox(height: 16),
        _PaymentSummaryCard(
          totalItemCount: cart.totalItemCount,
          uniqueMenuCount: cart.uniqueMenuCount,
          totalAmount: cart.totalAmount,
        ),
      ],
    );
  }
}

class _UnavailableItemsWarningCard extends StatelessWidget {
  const _UnavailableItemsWarningCard({
    required this.unavailableNames,
    required this.style,
    required this.onRemoveUnavailable,
  });

  final List<String> unavailableNames;
  final KopiKitaStatusStyle style;
  final VoidCallback onRemoveUnavailable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: style.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: style.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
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
                    'Menu habis di outlet ini: ${unavailableNames.join(', ')}. Hapus menu habis untuk melanjutkan.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: style.foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('cart_remove_unavailable_button'),
              onPressed: onRemoveUnavailable,
              style: OutlinedButton.styleFrom(
                foregroundColor: style.foreground,
                side: BorderSide(color: style.border),
              ),
              icon: const ExcludeSemantics(
                child: Icon(PhosphorIconsRegular.trash, size: 18),
              ),
              label: const Text('Hapus Menu Habis'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartOutletCard extends StatelessWidget {
  const _CartOutletCard({required this.outlet});

  final OutletModel outlet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final detailLine = outlet.locationDetail.isNotEmpty
        ? '${outlet.code} • ${outlet.locationDetail}'
        : outlet.code;

    return Card(
      color: colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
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
                        outlet.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        detailLine,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OutletStatusBadge(isOpenNow: outlet.isOpenNow),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: <Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    ExcludeSemantics(
                      child: Icon(
                        PhosphorIconsRegular.clock,
                        size: 14,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      outlet.formattedOperatingHours,
                      style: KopiKitaTypography.tabular(
                        theme.textTheme.bodySmall,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                Text(
                  '1 keranjang berlaku untuk 1 outlet pengambilan.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CartItemCard extends StatelessWidget {
  const _CartItemCard({
    required this.item,
    required this.isOutletOpen,
    required this.resolvedImageUrl,
    required this.onDecrement,
    required this.onIncrement,
    required this.onMaxLimitTap,
    required this.onRemove,
    this.isViolated = false,
  });

  final CartItemModel item;
  final bool isOutletOpen;
  final bool isViolated;
  final String? resolvedImageUrl;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final VoidCallback onMaxLimitTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;
    final menu = item.menu;
    final canIncrement = menu.isAvailable && isOutletOpen;

    return Opacity(
      opacity: menu.isAvailable ? 1.0 : 0.58,
      child: Card(
        key: Key('cart_item_card_${menu.id}'),
        shape: isViolated
            ? RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: statusColors.dibatalkan.border,
                  width: 1.5,
                ),
              )
            : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _CartItemThumbnail(
                    menuId: menu.id,
                    menuName: menu.name,
                    resolvedImageUrl: resolvedImageUrl,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          menu.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${RupiahFormatter.format(menu.basePrice)} / porsi',
                          style: KopiKitaTypography.tabular(
                            theme.textTheme.bodySmall,
                          ),
                        ),
                        if (!menu.isAvailable) ...<Widget>[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: statusColors.dibatalkan.background,
                              borderRadius: BorderRadius.circular(9999),
                              border: Border.all(
                                color: statusColors.dibatalkan.border,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                ExcludeSemantics(
                                  child: Icon(
                                    PhosphorIconsRegular.prohibit,
                                    size: 13,
                                    color: statusColors.dibatalkan.foreground,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Habis',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: statusColors.dibatalkan.foreground,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    key: Key('cart_remove_item_${menu.id}'),
                    tooltip: 'Hapus ${menu.name}',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: onRemove,
                    icon: Icon(
                      PhosphorIconsRegular.trash,
                      size: 20,
                      color: statusColors.dibatalkan.foreground,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Subtotal',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          RupiahFormatter.format(item.subtotal),
                          key: Key('cart_item_subtotal_${menu.id}'),
                          style: KopiKitaTypography.tabular(
                            theme.textTheme.titleMedium,
                          ).copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  QuantityStepper(
                    keyPrefix: 'cart_stepper',
                    menuId: menu.id,
                    itemName: menu.name,
                    quantity: item.quantity,
                    incrementDisabled: !canIncrement,
                    showMaxHint: false,
                    onDecrement: onDecrement,
                    onIncrement: canIncrement ? onIncrement : null,
                    onMaxLimitTap: onMaxLimitTap,
                  ),
                ],
              ),
              if (item.isAtMaxQuantity) ...<Widget>[
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    ExcludeSemantics(
                      child: Icon(
                        PhosphorIconsRegular.info,
                        size: 14,
                        color: statusColors.menunggu.foreground,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        CartController.maxQuantityFeedbackMessage,
                        key: Key('cart_stepper_max_hint_${menu.id}'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: statusColors.menunggu.foreground,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CartItemThumbnail extends StatelessWidget {
  const _CartItemThumbnail({
    required this.menuId,
    required this.menuName,
    required this.resolvedImageUrl,
  });

  final int menuId;
  final String menuName;
  final String? resolvedImageUrl;

  @override
  Widget build(BuildContext context) {
    final imageUrl = resolvedImageUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 56,
        height: 56,
        child: imageUrl == null
            ? const _CartImagePlaceholder()
            : Image.network(
                imageUrl,
                width: 56,
                height: 56,
                fit: BoxFit.cover,
                semanticLabel: menuName,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) {
                    return child;
                  }
                  return const _CartImagePlaceholder();
                },
                errorBuilder: (_, _, _) => const _CartImagePlaceholder(),
              ),
      ),
    );
  }
}

class _CartImagePlaceholder extends StatelessWidget {
  const _CartImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: 56,
      height: 56,
      color: colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: ExcludeSemantics(
        child: Icon(
          PhosphorIconsRegular.coffee,
          size: 24,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _CustomerNoteCard extends StatelessWidget {
  const _CustomerNoteCard({
    required this.noteController,
    required this.noteLength,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController noteController;
  final int noteLength;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                ExcludeSemantics(
                  child: Icon(
                    PhosphorIconsRegular.notePencil,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Catatan Pesanan',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusColors.selesai.background,
                    borderRadius: BorderRadius.circular(9999),
                    border: Border.all(color: statusColors.selesai.border),
                  ),
                  child: Text(
                    'Opsional',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: statusColors.selesai.foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('cart_customer_note_field'),
              controller: noteController,
              maxLength: CartController.maxCustomerNoteLength,
              minLines: 2,
              maxLines: 3,
              textInputAction: TextInputAction.done,
              style: theme.textTheme.bodyLarge,
              onChanged: onChanged,
              decoration: InputDecoration(
                hintText: 'Contoh: Es sedikit, tanpa gula tambahan...',
                counterText: '',
                suffixIcon: noteLength > 0
                    ? IconButton(
                        key: const Key('cart_clear_note_button'),
                        tooltip: 'Hapus catatan',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: onClear,
                        icon: const Icon(PhosphorIconsRegular.xCircle),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Catatan opsional akan dikirim ke barista (maks. 200 karakter).',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$noteLength/${CartController.maxCustomerNoteLength}',
                  key: const Key('cart_customer_note_counter'),
                  style: KopiKitaTypography.tabular(theme.textTheme.bodySmall)
                      .copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentSummaryCard extends StatelessWidget {
  const _PaymentSummaryCard({
    required this.totalItemCount,
    required this.uniqueMenuCount,
    required this.totalAmount,
  });

  final int totalItemCount;
  final int uniqueMenuCount;
  final int totalAmount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      color: colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Ringkasan Pembayaran',
              style: theme.textTheme.titleMedium?.copyWith(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Total Porsi',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(
                  '$totalItemCount porsi ($uniqueMenuCount menu)',
                  style: KopiKitaTypography.tabular(theme.textTheme.bodyMedium)
                      .copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 8),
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
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),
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
                  RupiahFormatter.format(totalAmount),
                  key: const Key('cart_total_amount'),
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

class _CartCheckoutBar extends StatelessWidget {
  const _CartCheckoutBar({
    required this.totalItemCount,
    required this.totalAmount,
    required this.canCheckout,
    required this.isSubmitting,
    required this.isOutletOpen,
    required this.hasUnavailableItems,
    required this.operatingHours,
    required this.onCheckoutPressed,
  });

  final int totalItemCount;
  final int totalAmount;
  final bool canCheckout;
  final bool isSubmitting;
  final bool isOutletOpen;
  final bool hasUnavailableItems;
  final String operatingHours;
  final VoidCallback onCheckoutPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final Widget buttonIcon;
    final String buttonLabel;
    if (isSubmitting) {
      buttonIcon = SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: colorScheme.onSurfaceVariant,
        ),
      );
      buttonLabel = 'Memproses Pesanan...';
    } else if (!isOutletOpen) {
      buttonIcon = const ExcludeSemantics(
        child: Icon(PhosphorIconsRegular.clock, size: 18),
      );
      buttonLabel = 'Outlet Tutup (Buka $operatingHours)';
    } else if (hasUnavailableItems) {
      buttonIcon = const ExcludeSemantics(
        child: Icon(PhosphorIconsRegular.warningCircle, size: 18),
      );
      buttonLabel = 'Ada Menu Habis di Keranjang';
    } else {
      buttonIcon = const ExcludeSemantics(
        child: Icon(PhosphorIconsBold.shoppingBag, size: 18),
      );
      buttonLabel = 'Buat Pesanan';
    }

    return Material(
      color: colorScheme.surface,
      shape: Border(top: BorderSide(color: colorScheme.outline)),
      child: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Total ($totalItemCount item)',
                          style: KopiKitaTypography.tabular(
                            theme.textTheme.bodyMedium,
                          ).copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        RupiahFormatter.format(totalAmount),
                        style: KopiKitaTypography.tabular(
                          theme.textTheme.titleLarge,
                        ).copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    key: const Key('cart_checkout_button'),
                    onPressed:
                        (canCheckout && !isSubmitting) ? onCheckoutPressed : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(double.infinity, 52),
                    ),
                    icon: buttonIcon,
                    label: Text(buttonLabel),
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
