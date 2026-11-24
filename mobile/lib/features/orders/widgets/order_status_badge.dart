import 'package:flutter/material.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../models/order_status.dart';

/// Semantic status pill pairing color, Phosphor icon, and explicit text (`DESIGN.md` §1 & §2.3).
class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({
    super.key,
    required this.status,
  });

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColors = theme.extension<KopiKitaStatusColors>()!;
    final style = status.styleFrom(statusColors);

    return Container(
      key: Key('order_status_badge_${status.apiValue}'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(color: style.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ExcludeSemantics(
            child: Icon(
              status.icon,
              size: 14,
              color: style.foreground,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            status.label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: style.foreground,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
