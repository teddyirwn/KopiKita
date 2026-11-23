import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';

/// Informative operating-hours banner displayed when an outlet is closed (`BR-07`).
class OutletClosedBanner extends StatelessWidget {
  const OutletClosedBanner({
    super.key,
    required this.operatingHours,
    this.title = 'Outlet sedang tutup',
    this.subtitle,
  });

  final String operatingHours;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColors = theme.extension<KopiKitaStatusColors>()!;
    final style = statusColors.dibatalkan;
    final resolvedSubtitle =
        subtitle ?? 'Pemesanan hanya diterima pukul $operatingHours.';

    return Container(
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
              PhosphorIconsRegular.clock,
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
                  title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: style.foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  resolvedSubtitle,
                  style: KopiKitaTypography.tabular(
                    theme.textTheme.bodySmall,
                  ).copyWith(color: style.foreground),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
