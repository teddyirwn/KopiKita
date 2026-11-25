import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../models/order_model.dart';
import 'order_status_badge.dart';

/// Dark Espresso Ink (`#171412`) pickup ticket highlighting the 6-character
/// `JetBrains Mono` `32px` pickup code (`DESIGN.md` §6.2, `BR-06`).
class PickupTicketCard extends StatelessWidget {
  const PickupTicketCard({
    super.key,
    required this.order,
  });

  final OrderModel order;

  Future<void> _copyPickupCode(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: order.pickupCode));
    if (!context.mounted) {
      return;
    }
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text('Kode pengambilan ${order.pickupCode} disalin.'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      key: const Key('pickup_ticket_card'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: KopiKitaColors.ticketBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: KopiKitaColors.ticketBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'KODE PENGAMBILAN',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: KopiKitaColors.mangoTango,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OrderStatusBadge(status: order.status),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    order.pickupCode,
                    key: const Key('order_ticket_pickup_code'),
                    style: KopiKitaTypography.pickupCode(),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              IconButton(
                key: const Key('order_ticket_copy_code_button'),
                tooltip: 'Salin kode pengambilan',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => _copyPickupCode(context),
                style: IconButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  foregroundColor: KopiKitaColors.linen,
                  side: const BorderSide(color: KopiKitaColors.ticketBorder),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(PhosphorIconsRegular.copy, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: KopiKitaColors.ticketBorder),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              const ExcludeSemantics(
                child: Icon(
                  PhosphorIconsRegular.clock,
                  size: 15,
                  color: KopiKitaColors.mutedDark,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  order.formattedCreatedAtWib,
                  style: KopiKitaTypography.tabular(theme.textTheme.bodySmall)
                      .copyWith(
                    color: KopiKitaColors.mutedDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Tunjukkan kode 6 karakter ini kepada barista saat pengambilan di konter.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: KopiKitaColors.linen.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}
