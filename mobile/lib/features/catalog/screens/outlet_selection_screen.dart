import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../../../core/widgets/kopikita_brand_mark.dart';
import '../../account/controllers/account_controller.dart';
import '../../account/data/account_repository.dart';
import '../../account/screens/edit_profile_screen.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../auth/models/user_model.dart';
import '../../cart/controllers/cart_controller.dart';
import '../../cart/screens/cart_screen.dart';
import '../../cart/widgets/floating_cart_bar.dart';
import '../../orders/controllers/order_controller.dart';
import '../controllers/catalog_controller.dart';
import '../models/outlet_model.dart';
import '../widgets/outlet_card.dart';
import 'menu_catalog_screen.dart';

/// `[MOB-02]` Primary customer ordering tab (`Outlet & Menu`) displaying a
/// clean greeting, operating hours, and the 3 office outlets with
/// server-authoritative `BUKA`/`TUTUP` indicators (`BR-07`).
class OutletSelectionScreen extends StatefulWidget {
  const OutletSelectionScreen({
    super.key,
    required this.authController,
    required this.catalogController,
    required this.cartController,
    required this.orderController,
    this.accountController,
    this.isEmbeddedTab = false,
    this.onOpenAccountSettings,
    this.onRefreshAll,
    this.onSubRouteChanged,
    this.activeOrdersPollingInterval = const Duration(seconds: 5),
    this.enableActiveOrdersAutoPolling = true,
  });

  final AuthController authController;
  final CatalogController catalogController;
  final CartController cartController;
  final OrderController orderController;
  final AccountController? accountController;
  final bool isEmbeddedTab;
  final VoidCallback? onOpenAccountSettings;
  final Future<void> Function()? onRefreshAll;
  final ValueChanged<bool>? onSubRouteChanged;
  final Duration activeOrdersPollingInterval;
  final bool enableActiveOrdersAutoPolling;

  @override
  State<OutletSelectionScreen> createState() => _OutletSelectionScreenState();
}

class _OutletSelectionScreenState extends State<OutletSelectionScreen> {
  late final AccountController _accountController;
  late final bool _ownsAccountController;

  @override
  void initState() {
    super.initState();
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
    if (!widget.isEmbeddedTab) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.catalogController.loadOutletsAndCategories();
          widget.orderController.loadActiveOrders();
        }
      });
    }
  }

  @override
  void dispose() {
    if (_ownsAccountController) {
      _accountController.dispose();
    }
    super.dispose();
  }

  Future<void> _openOutletCatalog(OutletModel outlet) async {
    widget.onSubRouteChanged?.call(true);
    widget.catalogController.selectOutlet(outlet);
    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MenuCatalogScreen(
            authController: widget.authController,
            catalogController: widget.catalogController,
            cartController: widget.cartController,
            orderController: widget.orderController,
            onOpenAccountSettings: _openProfileEditor,
          ),
        ),
      );
    } finally {
      if (mounted) {
        widget.onSubRouteChanged?.call(false);
      }
    }
  }

  Future<void> _openCartScreen() async {
    widget.onSubRouteChanged?.call(true);
    try {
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
            onOpenAccountSettings: _openProfileEditor,
          ),
        ),
      );
    } finally {
      if (mounted) {
        widget.onSubRouteChanged?.call(false);
      }
    }
  }

  Future<void> _openProfileEditor() async {
    if (widget.onOpenAccountSettings != null) {
      widget.onOpenAccountSettings!();
      return;
    }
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

  Future<void> _handleRefresh() async {
    if (widget.onRefreshAll != null) {
      await widget.onRefreshAll!();
      return;
    }
    await Future.wait<void>(<Future<void>>[
      widget.catalogController.loadOutletsAndCategories(forceRefresh: true),
      widget.orderController.loadActiveOrders(forceRefresh: true),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;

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

        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: const Row(
              children: <Widget>[
                KopiKitaBrandMark(
                  key: Key('home_brand_mark'),
                  size: 36,
                ),
                SizedBox(width: 10),
                Flexible(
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
                  child: const Icon(LucideIcons.shoppingBag),
                ),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: SafeArea(
            bottom: !widget.isEmbeddedTab,
            child: user == null
                ? const SizedBox.shrink()
                : RefreshIndicator(
                    onRefresh: _handleRefresh,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              _CompactGreetingHeader(user: user),
                              const SizedBox(height: 16),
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
                                      color: statusColors.diproses.background,
                                      borderRadius: BorderRadius.circular(9999),
                                      border: Border.all(
                                        color: statusColors.diproses.border,
                                      ),
                                    ),
                                    child: Text(
                                      '${outlets.length} Outlet',
                                      style: KopiKitaTypography.tabular(
                                        theme.textTheme.bodySmall,
                                      ).copyWith(
                                        color: statusColors.diproses.foreground,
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
                                _LoadingOutletsCard(colorScheme: colorScheme)
                              else if (errorMessage != null && outlets.isEmpty)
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
                                for (int i = 0; i < outlets.length; i++) ...<Widget>[
                                  OutletCard(
                                    outlet: outlets[i],
                                    isSelected: widget.catalogController
                                            .selectedOutlet?.id ==
                                        outlets[i].id,
                                    onTap: () => _openOutletCatalog(outlets[i]),
                                  ),
                                  if (i < outlets.length - 1)
                                    const SizedBox(height: 12),
                                ],
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
          bottomNavigationBar: widget.cartController.isNotEmpty &&
                  widget.cartController.outlet != null
              ? FloatingCartBar(
                  outlet: widget.cartController.outlet!,
                  totalItemCount: widget.cartController.totalItemCount,
                  totalAmount: widget.cartController.totalAmount,
                  includeBottomSafeArea: !widget.isEmbeddedTab,
                  onTap: _openCartScreen,
                )
              : null,
        );
      },
    );
  }
}

class _CompactGreetingHeader extends StatelessWidget {
  const _CompactGreetingHeader({required this.user});

  final UserModel user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      key: const Key('home_compact_greeting'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Halo, ${user.name}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              ExcludeSemantics(
                child: Icon(
                  LucideIcons.clock,
                  size: 14,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Pre-Order 07.00–17.00 WIB',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KopiKitaTypography.tabular(theme.textTheme.bodySmall),
                ),
              ),
            ],
          ),
        ],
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
                    LucideIcons.circleAlert,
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
                child: Icon(LucideIcons.refreshCw, size: 18),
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
                LucideIcons.store,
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
                child: Icon(LucideIcons.refreshCw, size: 18),
              ),
              label: const Text('Muat Ulang'),
            ),
          ],
        ),
      ),
    );
  }
}
