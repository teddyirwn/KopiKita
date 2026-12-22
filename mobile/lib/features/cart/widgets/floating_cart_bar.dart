import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../../../core/utils/rupiah_formatter.dart';
import '../../catalog/models/outlet_model.dart';

/// Persistent bottom cart summary bar rendered via `Scaffold.bottomNavigationBar`
/// using Mango Tango (`#FF7F43`) + Espresso Ink (`#171412`) per `DESIGN.md`.
class FloatingCartBar extends StatelessWidget {
  const FloatingCartBar({
    super.key,
    required this.outlet,
    required this.totalItemCount,
    required this.totalAmount,
    required this.onTap,
    this.isDifferentOutlet = false,
    this.includeBottomSafeArea = true,
  });

  final OutletModel outlet;
  final int totalItemCount;
  final int totalAmount;
  final VoidCallback onTap;
  final bool isDifferentOutlet;
  final bool includeBottomSafeArea;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final String outletSubtitle;
    if (!outlet.isOpenNow) {
      outletSubtitle = '${outlet.name} • TUTUP';
    } else if (isDifferentOutlet) {
      outletSubtitle = 'Keranjang aktif: ${outlet.name}';
    } else {
      outletSubtitle = outlet.name;
    }

    final content = Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        includeBottomSafeArea ? 12 : 10,
      ),
      child: Align(
        alignment: Alignment.topCenter,
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Semantics(
            button: true,
            label:
                'Buka keranjang, $totalItemCount item, total ${RupiahFormatter.format(totalAmount)}',
            child: Material(
              color: colorScheme.primary,
              elevation: 3,
              shadowColor: KopiKitaColors.espressoInk.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const Key('floating_cart_bar'),
                onTap: onTap,
                borderRadius: BorderRadius.circular(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: <Widget>[
                        ExcludeSemantics(
                          child: Icon(
                            LucideIcons.shoppingBag,
                            color: colorScheme.onPrimary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '$totalItemCount item di keranjang',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: KopiKitaTypography.tabular(
                                  theme.textTheme.bodyMedium,
                                ).copyWith(
                                  color: colorScheme.onPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                outletSubtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onPrimary
                                      .withValues(alpha: 0.85),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          RupiahFormatter.format(totalAmount),
                          maxLines: 1,
                          softWrap: false,
                          style: KopiKitaTypography.tabular(
                            theme.textTheme.titleMedium,
                          ).copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onPrimary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ExcludeSemantics(
                          child: Icon(
                            LucideIcons.arrowRight,
                            color: colorScheme.onPrimary,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (!includeBottomSafeArea) {
      return content;
    }
    return SafeArea(top: false, child: content);
  }
}
