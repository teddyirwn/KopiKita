import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../../auth/controllers/auth_controller.dart';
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
  });

  final AuthController authController;
  final CatalogController catalogController;

  @override
  State<OutletSelectionScreen> createState() => _OutletSelectionScreenState();
}

class _OutletSelectionScreenState extends State<OutletSelectionScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.catalogController.loadOutletsAndCategories();
      }
    });
  }

  void _openOutletCatalog(OutletModel outlet) {
    widget.catalogController.selectOutlet(outlet);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MenuCatalogScreen(
          authController: widget.authController,
          catalogController: widget.catalogController,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;
    final isDark = theme.brightness == Brightness.dark;
    final platformBrightness = MediaQuery.platformBrightnessOf(context);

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
            const Text('KopiKita'),
          ],
        ),
        actions: <Widget>[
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
        child: ListenableBuilder(
          listenable: Listenable.merge(<Listenable>[
            widget.authController,
            widget.catalogController,
          ]),
          builder: (context, _) {
            final user = widget.authController.currentUser;
            if (user == null) {
              return const SizedBox.shrink();
            }

            final outlets = widget.catalogController.outlets;
            final isLoading = widget.catalogController.isLoadingOutlets;
            final errorMessage = widget.catalogController.outletsError;

            return RefreshIndicator(
              onRefresh: () => widget.catalogController.loadOutletsAndCategories(
                forceRefresh: true,
              ),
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
                              name: user.name,
                              email: user.email,
                              phoneNumber: user.phoneNumber ?? '-',
                              useMockApi: widget.authController.useMockApi,
                            ),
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
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CustomerWelcomeCard extends StatelessWidget {
  const _CustomerWelcomeCard({
    required this.name,
    required this.email,
    required this.phoneNumber,
    required this.useMockApi,
  });

  final String name;
  final String email;
  final String phoneNumber;
  final bool useMockApi;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;
    final modeStyle =
        useMockApi ? statusColors.diproses : statusColors.siapDiambil;

    return Card(
      color: colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colorScheme.outline),
                  ),
                  child: ExcludeSemantics(
                    child: Icon(
                      PhosphorIconsRegular.user,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        name,
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        email,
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
            Wrap(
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
                    Text(
                      phoneNumber,
                      style: KopiKitaTypography.tabular(
                        theme.textTheme.bodySmall,
                      ).copyWith(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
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
                    Text(
                      'Pre-Order 07.00–17.00 WIB',
                      style: KopiKitaTypography.tabular(
                        theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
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
