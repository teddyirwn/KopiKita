import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../../../core/utils/rupiah_formatter.dart';
import '../../auth/controllers/auth_controller.dart';
import '../models/order_item_model.dart';
import '../models/order_model.dart';
import '../widgets/pickup_ticket_card.dart';

/// `[MOB-04]` Active pre-order ticket screen displaying the dark 6-character
/// pickup code card (`DESIGN.md` §6.2) and immutable price-snapshot items (`BR-05`).
class OrderTicketScreen extends StatelessWidget {
  const OrderTicketScreen({
    super.key,
    required this.authController,
    required this.order,
    this.showOrderCreatedBanner = false,
    this.onCancelPressed,
    this.onBackToCatalog,
    this.backButtonLabel = 'Kembali ke Katalog',
    this.backButtonIcon = PhosphorIconsRegular.coffee,
  });

  final AuthController authController;
  final OrderModel order;
  final bool showOrderCreatedBanner;
  final VoidCallback? onCancelPressed;
  final VoidCallback? onBackToCatalog;
  final String backButtonLabel;
  final IconData backButtonIcon;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: authController,
      builder: (context, _) {
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        final statusColors = theme.extension<KopiKitaStatusColors>()!;
        final isDark = theme.brightness == Brightness.dark;
        final platformBrightness = MediaQuery.platformBrightnessOf(context);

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
              IconButton(
                tooltip: isDark
                    ? 'Beralih ke Mode Terang'
                    : 'Beralih ke Mode Gelap',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () =>
                    authController.toggleThemeMode(platformBrightness),
                icon: Icon(
                  isDark ? PhosphorIconsRegular.sun : PhosphorIconsRegular.moon,
                ),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (showOrderCreatedBanner) ...<Widget>[
                        _OrderCreatedBanner(style: statusColors.siapDiambil),
                        const SizedBox(height: 14),
                      ],
                      PickupTicketCard(order: order),
                      const SizedBox(height: 14),
                      _TicketOutletCard(outlet: order.outlet),
                      const SizedBox(height: 14),
                      _TicketItemsSummaryCard(
                        order: order,
                        colorScheme: colorScheme,
                      ),
                      if (order.status.canCustomerCancel &&
                          onCancelPressed != null) ...<Widget>[
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          key: const Key('order_ticket_cancel_button'),
                          onPressed: onCancelPressed,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 48),
                            foregroundColor: statusColors.dibatalkan.foreground,
                            side: BorderSide(
                              color: statusColors.dibatalkan.border,
                            ),
                          ),
                          icon: const ExcludeSemantics(
                            child: Icon(PhosphorIconsRegular.xCircle, size: 18),
                          ),
                          label: const Text('Batalkan Pesanan'),
                        ),
                      ],
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        key: const Key('order_ticket_back_to_catalog_button'),
                        onPressed:
                            onBackToCatalog ?? () => Navigator.of(context).pop(),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(double.infinity, 48),
                        ),
                        icon: ExcludeSemantics(
                          child: Icon(backButtonIcon, size: 18),
                        ),
                        label: Text(backButtonLabel),
                      ),
                    ],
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
