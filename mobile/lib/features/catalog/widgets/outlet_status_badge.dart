import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';

/// Displays server-authoritative outlet open/closed status (`BR-07`).
class OutletStatusBadge extends StatelessWidget {
  const OutletStatusBadge({
    super.key,
    required this.isOpenNow,
  });

  final bool isOpenNow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColors = theme.extension<KopiKitaStatusColors>()!;
    final style =
        isOpenNow ? statusColors.siapDiambil : statusColors.dibatalkan;

    return Container(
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
              isOpenNow
                  ? PhosphorIconsRegular.checkCircle
                  : PhosphorIconsRegular.clock,
              size: 14,
              color: style.foreground,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            isOpenNow ? 'BUKA' : 'TUTUP',
            style: theme.textTheme.bodySmall?.copyWith(
              color: style.foreground,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}
