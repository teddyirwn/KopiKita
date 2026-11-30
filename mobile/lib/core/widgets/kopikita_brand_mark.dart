import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/kopikita_theme.dart';

/// Decorative brand mark rendering the official KopiKita logo asset inside a
/// Linen-framed rounded container with a theme-aware border.
class KopiKitaBrandMark extends StatelessWidget {
  const KopiKitaBrandMark({
    super.key,
    this.size = 36,
    this.borderRadius,
  });

  static const String logoAssetPath = 'assets/images/logo.png';

  final double size;
  final double? borderRadius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedRadius = borderRadius ?? (size * 0.28).clamp(8.0, 16.0);
    final resolvedPadding = (size * 0.12).clamp(3.0, 8.0);

    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(resolvedPadding),
        decoration: BoxDecoration(
          color: KopiKitaColors.linen,
          border: Border.all(
            color: isDark
                ? KopiKitaColors.mangoTango.withValues(alpha: 0.45)
                : KopiKitaColors.outlineLight,
          ),
          borderRadius: BorderRadius.circular(resolvedRadius),
        ),
        child: Image.asset(
          logoAssetPath,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => Icon(
            LucideIcons.coffee,
            color: KopiKitaColors.espressoInk,
            size: size * 0.56,
          ),
        ),
      ),
    );
  }
}
