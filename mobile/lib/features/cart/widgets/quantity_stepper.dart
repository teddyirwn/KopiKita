import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';

/// Accessible `- [qty] +` stepper enforcing the `BR-03` max 5 portions per menu limit
/// with `>= 48x48dp` touch targets and inline max-limit feedback.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.menuId,
    required this.itemName,
    required this.quantity,
    this.maxQuantity = 5,
    this.keyPrefix = 'stepper',
    this.incrementDisabled = false,
    this.showMaxHint = true,
    this.hintAlignment = CrossAxisAlignment.end,
    required this.onDecrement,
    required this.onIncrement,
    this.onMaxLimitTap,
  });

  final int menuId;
  final String itemName;
  final int quantity;
  final int maxQuantity;
  final String keyPrefix;
  final bool incrementDisabled;
  final bool showMaxHint;
  final CrossAxisAlignment hintAlignment;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;
  final VoidCallback? onMaxLimitTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;
    final isAtMax = quantity >= maxQuantity;
    final canIncrement = !incrementDisabled && !isAtMax && onIncrement != null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: hintAlignment,
      children: <Widget>[
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            IconButton(
              key: Key('${keyPrefix}_decrement_$menuId'),
              tooltip:
                  quantity <= 1 ? 'Hapus $itemName' : 'Kurangi $itemName',
              onPressed: onDecrement,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              style: IconButton.styleFrom(
                minimumSize: const Size(48, 48),
                backgroundColor: colorScheme.surfaceContainerHighest,
                foregroundColor: colorScheme.onSurface,
                side: BorderSide(color: colorScheme.outline),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(PhosphorIconsBold.minus, size: 18),
            ),
            SizedBox(
              width: 32,
              child: Text(
                '$quantity',
                key: Key('${keyPrefix}_qty_$menuId'),
                textAlign: TextAlign.center,
                style: KopiKitaTypography.tabular(
                  theme.textTheme.titleMedium,
                ).copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
            Tooltip(
              message: isAtMax
                  ? 'Maksimal $maxQuantity porsi per menu'
                  : 'Tambah $itemName',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: (isAtMax && !incrementDisabled) ? onMaxLimitTap : null,
                child: IconButton(
                  key: Key('${keyPrefix}_increment_$menuId'),
                  onPressed: canIncrement ? onIncrement : null,
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  style: IconButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    backgroundColor: colorScheme.primary,
                    foregroundColor: colorScheme.onPrimary,
                    disabledBackgroundColor:
                        colorScheme.surfaceContainerHighest,
                    disabledForegroundColor:
                        colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                    side: canIncrement
                        ? BorderSide.none
                        : BorderSide(color: colorScheme.outline),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(PhosphorIconsBold.plus, size: 18),
                ),
              ),
            ),
          ],
        ),
        if (showMaxHint && isAtMax) ...<Widget>[
          const SizedBox(height: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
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
                  'Maksimal $maxQuantity porsi per menu',
                  key: Key('${keyPrefix}_max_hint_$menuId'),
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
    );
  }
}
