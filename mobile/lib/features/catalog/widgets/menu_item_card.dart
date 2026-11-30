import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../../../core/utils/rupiah_formatter.dart';
import '../../cart/controllers/cart_controller.dart';
import '../../cart/widgets/quantity_stepper.dart';
import '../models/menu_model.dart';
import '../utils/category_icon_resolver.dart';

/// Displays a single menu card with thumbnail fallback, sold-out dimming (`BR-04`),
/// accessible `>= 48dp` add button, and inline `BR-03` max-5 stepper when in cart.
class MenuItemCard extends StatelessWidget {
  const MenuItemCard({
    super.key,
    required this.menu,
    required this.isOutletOpen,
    required this.resolvedImageUrl,
    required this.onAddPressed,
    this.quantity = 0,
    this.onIncrement,
    this.onDecrement,
    this.onMaxLimitTap,
  });

  final MenuModel menu;
  final bool isOutletOpen;
  final String? resolvedImageUrl;
  final VoidCallback? onAddPressed;
  final int quantity;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;
  final VoidCallback? onMaxLimitTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;
    final canOrder = menu.isAvailable && isOutletOpen;

    final String buttonTooltip;
    if (!isOutletOpen) {
      buttonTooltip = 'Outlet sedang tutup (07.00–17.00 WIB)';
    } else if (!menu.isAvailable) {
      buttonTooltip = 'Menu sedang habis di outlet ini';
    } else {
      buttonTooltip = 'Tambah ${menu.name}';
    }

    return Opacity(
      key: Key('menu_card_opacity_${menu.id}'),
      opacity: menu.isAvailable ? 1.0 : 0.58,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _MenuThumbnail(
                    menuId: menu.id,
                    menuName: menu.name,
                    resolvedImageUrl: resolvedImageUrl,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  ExcludeSemantics(
                                    child: Icon(
                                      CategoryIconResolver.resolve(
                                        menu.category.icon,
                                        slug: menu.category.slug,
                                      ),
                                      size: 13,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      menu.category.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!menu.isAvailable) ...<Widget>[
                              const SizedBox(width: 8),
                              _SoldOutBadge(
                                key: Key('menu_sold_out_badge_${menu.id}'),
                                style: statusColors.dibatalkan,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          menu.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (menu.description.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 3),
                          Text(
                            menu.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          RupiahFormatter.format(menu.basePrice),
                          key: Key('menu_price_${menu.id}'),
                          maxLines: 1,
                          softWrap: false,
                          style: KopiKitaTypography.tabular(
                            theme.textTheme.titleMedium,
                          ).copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (quantity > 0)
                    QuantityStepper(
                      keyPrefix: 'menu_stepper',
                      menuId: menu.id,
                      itemName: menu.name,
                      quantity: quantity,
                      incrementDisabled: !canOrder,
                      showMaxHint: false,
                      onDecrement: onDecrement,
                      onIncrement: canOrder ? onIncrement : null,
                      onMaxLimitTap: onMaxLimitTap,
                    )
                  else
                    Tooltip(
                      message: buttonTooltip,
                      child: FilledButton.icon(
                        key: Key('menu_add_button_${menu.id}'),
                        onPressed: canOrder ? onAddPressed : null,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                        icon: const ExcludeSemantics(
                          child: Icon(LucideIcons.plus, size: 16),
                        ),
                        label: const Text('Tambah'),
                      ),
                    ),
                ],
              ),
              if (quantity >= CartController.maxQuantityPerMenu) ...<Widget>[
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    ExcludeSemantics(
                      child: Icon(
                        LucideIcons.info,
                        size: 14,
                        color: statusColors.menunggu.foreground,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        CartController.maxQuantityFeedbackMessage,
                        key: Key('menu_stepper_max_hint_${menu.id}'),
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
          ),
        ),
      ),
    );
  }
}

class _MenuThumbnail extends StatelessWidget {
  const _MenuThumbnail({
    required this.menuId,
    required this.menuName,
    required this.resolvedImageUrl,
  });

  final int menuId;
  final String menuName;
  final String? resolvedImageUrl;

  @override
  Widget build(BuildContext context) {
    final imageUrl = resolvedImageUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 80,
        height: 80,
        child: imageUrl == null
            ? _MenuImagePlaceholder(
                key: Key('menu_image_placeholder_$menuId'),
              )
            : Image.network(
                imageUrl,
                width: 80,
                height: 80,
                fit: BoxFit.cover,
                semanticLabel: menuName,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) {
                    return child;
                  }
                  return const _MenuImagePlaceholder();
                },
                errorBuilder: (_, _, _) => _MenuImagePlaceholder(
                  key: Key('menu_image_placeholder_$menuId'),
                ),
              ),
      ),
    );
  }
}

class _MenuImagePlaceholder extends StatelessWidget {
  const _MenuImagePlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: 80,
      height: 80,
      color: colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: ExcludeSemantics(
        child: Icon(
          LucideIcons.coffee,
          size: 28,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _SoldOutBadge extends StatelessWidget {
  const _SoldOutBadge({
    super.key,
    required this.style,
  });

  final KopiKitaStatusStyle style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
              LucideIcons.ban,
              size: 13,
              color: style.foreground,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            'Habis',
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
