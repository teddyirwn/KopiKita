import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../cart/controllers/cart_controller.dart';
import '../../cart/screens/cart_screen.dart';
import '../../cart/widgets/floating_cart_bar.dart';
import '../../cart/widgets/outlet_switch_confirm_dialog.dart';
import '../../orders/controllers/order_controller.dart';
import '../controllers/catalog_controller.dart';
import '../models/menu_model.dart';
import '../models/outlet_model.dart';
import '../widgets/category_filter_bar.dart';
import '../widgets/menu_item_card.dart';
import '../widgets/outlet_closed_banner.dart';
import '../widgets/outlet_status_badge.dart';
import '../widgets/outlet_switcher_sheet.dart';

/// `[MOB-02]` & `[MOB-03]` Outlet-scoped 12-menu catalog screen with 4 category
/// icon tabs, debounced search, `Habis` indicator (`BR-04`), closed banner (`BR-07`),
/// inline max-5 portion stepper (`BR-03`), and floating cart bar.
class MenuCatalogScreen extends StatefulWidget {
  const MenuCatalogScreen({
    super.key,
    required this.authController,
    required this.catalogController,
    required this.cartController,
    required this.orderController,
    this.onAddMenu,
    this.onOpenAccountSettings,
  });

  final AuthController authController;
  final CatalogController catalogController;
  final CartController cartController;
  final OrderController orderController;
  final ValueChanged<MenuModel>? onAddMenu;
  final VoidCallback? onOpenAccountSettings;

  @override
  State<MenuCatalogScreen> createState() => _MenuCatalogScreenState();
}

class _MenuCatalogScreenState extends State<MenuCatalogScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: widget.catalogController.searchQuery,
    );
    widget.catalogController.addListener(_syncSearchController);
  }

  @override
  void dispose() {
    widget.catalogController.removeListener(_syncSearchController);
    _searchController.dispose();
    super.dispose();
  }

  void _syncSearchController() {
    final controllerQuery = widget.catalogController.searchQuery;
    if (controllerQuery.isEmpty && _searchController.text.isNotEmpty) {
      _searchController.clear();
    }
  }

  Future<void> _openOutletSwitcher(OutletModel activeOutlet) async {
    final outlets = widget.catalogController.outlets;
    if (outlets.isEmpty) {
      return;
    }

    final picked = await showOutletSwitcherSheet(
      context,
      outlets: outlets,
      selectedOutletId: activeOutlet.id,
    );

    if (picked != null && picked.id != activeOutlet.id && mounted) {
      _searchController.clear();
      await widget.catalogController.selectOutlet(picked);
    }
  }

  void _handleClearSearch() {
    _searchController.clear();
    widget.catalogController.submitSearchImmediately('');
  }

  void _handleResetFilters() {
    _searchController.clear();
    widget.catalogController.clearFilters();
  }

  void _openCartScreen([OutletModel? fallbackOutlet]) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CartScreen(
          authController: widget.authController,
          catalogController: widget.catalogController,
          cartController: widget.cartController,
          orderController: widget.orderController,
          fallbackOutlet: fallbackOutlet,
          onOpenAccountSettings: widget.onOpenAccountSettings,
        ),
      ),
    );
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

  Future<void> _handleAddMenu(OutletModel activeOutlet, MenuModel menu) async {
    if (widget.onAddMenu != null) {
      widget.onAddMenu!(menu);
      return;
    }
    if (!menu.isAvailable || !activeOutlet.isOpenNow) {
      return;
    }

    if (widget.cartController.requiresOutletSwitch(activeOutlet.id)) {
      final currentOutlet = widget.cartController.outlet!;
      final confirmed = await showOutletSwitchConfirmDialog(
        context,
        currentOutlet: currentOutlet,
        targetOutlet: activeOutlet,
        currentItemCount: widget.cartController.totalItemCount,
        menuName: menu.name,
      );
      if (confirmed && mounted) {
        widget.cartController.replaceOutletAndAdd(
          outlet: activeOutlet,
          menu: menu,
        );
      }
      return;
    }

    final status = widget.cartController.addItem(
      outlet: activeOutlet,
      menu: menu,
    );
    if (status == CartAddStatus.reachedMaxLimit ||
        status == CartAddStatus.alreadyAtMaxLimit) {
      _showMaxLimitFeedback();
    }
  }

  void _handleIncrementMenu(OutletModel activeOutlet, MenuModel menu) {
    if (!menu.isAvailable || !activeOutlet.isOpenNow) {
      return;
    }
    final status = widget.cartController.addItem(
      outlet: activeOutlet,
      menu: menu,
    );
    if (status == CartAddStatus.reachedMaxLimit ||
        status == CartAddStatus.alreadyAtMaxLimit) {
      _showMaxLimitFeedback();
    }
  }

  void _handleDecrementMenu(MenuModel menu) {
    widget.cartController.decrementItem(menu.id);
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
      ]),
      builder: (context, _) {
        final activeOutlet = widget.catalogController.selectedOutlet;
        if (activeOutlet == null) {
          return Scaffold(
            appBar: AppBar(
              leading: IconButton(
                tooltip: 'Kembali',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(PhosphorIconsRegular.arrowLeft),
              ),
              title: const Text('Katalog Menu'),
            ),
            body: const Center(
              child: Text('Pilih outlet terlebih dahulu.'),
            ),
          );
        }

        final categories = widget.catalogController.categories;
        final menus = widget.catalogController.menus;
        final isLoadingMenus = widget.catalogController.isLoadingMenus;
        final menusError = widget.catalogController.menusError;
        final unavailableCount = widget.catalogController.unavailableCount;

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            leading: IconButton(
              tooltip: 'Kembali ke daftar outlet',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(PhosphorIconsRegular.arrowLeft),
            ),
            title: Semantics(
              button: true,
              label: 'Ganti outlet, aktif ${activeOutlet.name}',
              child: InkWell(
                key: const Key('outlet_switcher_button'),
                onTap: () => _openOutletSwitcher(activeOutlet),
                borderRadius: BorderRadius.circular(12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Text(
                                activeOutlet.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${activeOutlet.code} • ${activeOutlet.formattedOperatingHours}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: KopiKitaTypography.tabular(
                                  theme.textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        OutletStatusBadge(isOpenNow: activeOutlet.isOpenNow),
                        const SizedBox(width: 4),
                        ExcludeSemantics(
                          child: Icon(
                            PhosphorIconsRegular.caretDown,
                            size: 16,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            actions: <Widget>[
              IconButton(
                key: const Key('catalog_cart_button'),
                tooltip: 'Keranjang belanja',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => _openCartScreen(activeOutlet),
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
              const SizedBox(width: 4),
            ],
          ),
          body: SafeArea(
            child: RefreshIndicator(
              onRefresh: widget.catalogController.refreshCatalog,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final useTwoColumns = constraints.maxWidth >= 760;
                  final horizontalPadding = constraints.maxWidth >= 900
                      ? (constraints.maxWidth - 868) / 2
                      : 0.0;

                  return CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: <Widget>[
                      SliverPadding(
                        padding: EdgeInsets.symmetric(
                          horizontal: horizontalPadding,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              if (!activeOutlet.isOpenNow)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    8,
                                    16,
                                    4,
                                  ),
                                  child: OutletClosedBanner(
                                    key: const Key('outlet_closed_banner'),
                                    operatingHours:
                                        activeOutlet.formattedOperatingHours,
                                  ),
                                ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  12,
                                  16,
                                  10,
                                ),
                                child: TextField(
                                  key: const Key('menu_search_field'),
                                  controller: _searchController,
                                  textInputAction: TextInputAction.search,
                                  onChanged:
                                      widget.catalogController.onSearchChanged,
                                  onSubmitted: widget.catalogController
                                      .submitSearchImmediately,
                                  style: theme.textTheme.bodyLarge,
                                  decoration: InputDecoration(
                                    hintText: 'Cari menu kopi atau camilan...',
                                    prefixIcon: const ExcludeSemantics(
                                      child: Icon(
                                        PhosphorIconsRegular.magnifyingGlass,
                                      ),
                                    ),
                                    suffixIcon: _searchController
                                            .text.isNotEmpty
                                        ? IconButton(
                                            key: const Key(
                                              'menu_search_clear_button',
                                            ),
                                            tooltip: 'Hapus pencarian',
                                            constraints: const BoxConstraints(
                                              minWidth: 48,
                                              minHeight: 48,
                                            ),
                                            onPressed: _handleClearSearch,
                                            icon: const Icon(
                                              PhosphorIconsRegular.xCircle,
                                            ),
                                          )
                                        : null,
                                  ),
                                ),
                              ),
                              CategoryFilterBar(
                                categories: categories,
                                selectedCategoryId:
                                    widget.catalogController.selectedCategoryId,
                                onSelected:
                                    widget.catalogController.selectCategory,
                              ),
                              if (isLoadingMenus && menus.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    8,
                                    16,
                                    0,
                                  ),
                                  child: LinearProgressIndicator(
                                    minHeight: 3,
                                    borderRadius: BorderRadius.circular(9999),
                                  ),
                                ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  12,
                                  16,
                                  10,
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        'Menampilkan ${menus.length} menu',
                                        style: KopiKitaTypography.tabular(
                                          theme.textTheme.bodySmall,
                                        ).copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                    if (unavailableCount > 0)
                                      Text(
                                        '$unavailableCount habis',
                                        style: KopiKitaTypography.tabular(
                                          theme.textTheme.bodySmall,
                                        ).copyWith(
                                          color:
                                              statusColors.dibatalkan.foreground,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (isLoadingMenus && menus.isEmpty)
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            horizontalPadding + 16,
                            12,
                            horizontalPadding + 16,
                            24,
                          ),
                          sliver: SliverToBoxAdapter(
                            child: _LoadingMenusCard(colorScheme: colorScheme),
                          ),
                        )
                      else if (menusError != null && menus.isEmpty)
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            horizontalPadding + 16,
                            12,
                            horizontalPadding + 16,
                            24,
                          ),
                          sliver: SliverToBoxAdapter(
                            child: _ErrorMenusCard(
                              message: menusError,
                              style: statusColors.dibatalkan,
                              onRetry: widget.catalogController
                                  .loadMenusForSelectedOutlet,
                            ),
                          ),
                        )
                      else if (menus.isEmpty)
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            horizontalPadding + 16,
                            12,
                            horizontalPadding + 16,
                            24,
                          ),
                          sliver: SliverToBoxAdapter(
                            child: _EmptyMenusCard(
                              hasActiveFilters:
                                  widget.catalogController.hasActiveFilters,
                              onResetFilters: _handleResetFilters,
                            ),
                          ),
                        )
                      else ...<Widget>[
                        if (menusError != null)
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              horizontalPadding + 16,
                              0,
                              horizontalPadding + 16,
                              12,
                            ),
                            sliver: SliverToBoxAdapter(
                              child: _ErrorMenusCard(
                                message: menusError,
                                style: statusColors.dibatalkan,
                                onRetry: widget.catalogController
                                    .loadMenusForSelectedOutlet,
                              ),
                            ),
                          ),
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            horizontalPadding + 16,
                            0,
                            horizontalPadding + 16,
                            24,
                          ),
                          sliver: useTwoColumns
                              ? _buildTwoColumnMenuSliver(
                                  activeOutlet: activeOutlet,
                                  menus: menus,
                                )
                              : _buildSingleColumnMenuSliver(
                                  activeOutlet: activeOutlet,
                                  menus: menus,
                                ),
                        ),
                      ],
                    ],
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
                  isDifferentOutlet:
                      widget.cartController.outlet!.id != activeOutlet.id,
                  onTap: () => _openCartScreen(activeOutlet),
                )
              : null,
        );
      },
    );
  }

  Widget _buildMenuCard(OutletModel activeOutlet, MenuModel menu) {
    final resolvedImageUrl =
        widget.authController.config.resolveMediaUrl(menu.imageUrl);
    final quantity = widget.cartController.quantityForMenu(
      menu.id,
      outletId: activeOutlet.id,
    );
    return MenuItemCard(
      menu: menu,
      isOutletOpen: activeOutlet.isOpenNow,
      resolvedImageUrl: resolvedImageUrl,
      quantity: quantity,
      onAddPressed: () => _handleAddMenu(activeOutlet, menu),
      onIncrement: () => _handleIncrementMenu(activeOutlet, menu),
      onDecrement: () => _handleDecrementMenu(menu),
      onMaxLimitTap: _showMaxLimitFeedback,
    );
  }

  Widget _buildSingleColumnMenuSliver({
    required OutletModel activeOutlet,
    required List<MenuModel> menus,
  }) {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: index < menus.length - 1 ? 12 : 0,
            ),
            child: _buildMenuCard(activeOutlet, menus[index]),
          );
        },
        childCount: menus.length,
      ),
    );
  }

  Widget _buildTwoColumnMenuSliver({
    required OutletModel activeOutlet,
    required List<MenuModel> menus,
  }) {
    final rowCount = (menus.length / 2).ceil();
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, rowIndex) {
          final leftIndex = rowIndex * 2;
          final rightIndex = leftIndex + 1;
          final hasRight = rightIndex < menus.length;

          return Padding(
            padding: EdgeInsets.only(bottom: rowIndex < rowCount - 1 ? 12 : 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: _buildMenuCard(activeOutlet, menus[leftIndex]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: hasRight
                      ? _buildMenuCard(activeOutlet, menus[rightIndex])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          );
        },
        childCount: rowCount,
      ),
    );
  }
}

class _LoadingMenusCard extends StatelessWidget {
  const _LoadingMenusCard({required this.colorScheme});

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
              'Memuat katalog menu...',
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorMenusCard extends StatelessWidget {
  const _ErrorMenusCard({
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
              key: const Key('retry_menus_button'),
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

class _EmptyMenusCard extends StatelessWidget {
  const _EmptyMenusCard({
    required this.hasActiveFilters,
    required this.onResetFilters,
  });

  final bool hasActiveFilters;
  final VoidCallback onResetFilters;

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
                PhosphorIconsRegular.coffee,
                size: 36,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              hasActiveFilters
                  ? 'Menu tidak ditemukan untuk filter saat ini.'
                  : 'Belum ada menu tersedia di outlet ini.',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            if (hasActiveFilters) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                'Coba ubah kata kunci pencarian atau pilih kategori lain.',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                key: const Key('catalog_reset_filter_button'),
                onPressed: onResetFilters,
                icon: const ExcludeSemantics(
                  child: Icon(PhosphorIconsRegular.arrowClockwise, size: 18),
                ),
                label: const Text('Reset Filter'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
