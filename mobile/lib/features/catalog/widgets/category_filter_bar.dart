import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../models/category_model.dart';
import '../utils/category_icon_resolver.dart';

/// Horizontal filter tabs for `Semua` and the 4 menu categories with icons.
class CategoryFilterBar extends StatelessWidget {
  const CategoryFilterBar({
    super.key,
    required this.categories,
    required this.selectedCategoryId,
    required this.onSelected,
  });

  final List<CategoryModel> categories;
  final int? selectedCategoryId;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: <Widget>[
          _CategoryTabChip(
            chipKey: const Key('category_tab_all'),
            label: 'Semua',
            icon: PhosphorIconsRegular.squaresFour,
            isSelected: selectedCategoryId == null,
            onTap: () => onSelected(null),
          ),
          for (final category in categories) ...<Widget>[
            const SizedBox(width: 8),
            _CategoryTabChip(
              chipKey: Key('category_tab_${category.id}'),
              label: category.name,
              icon: CategoryIconResolver.resolve(
                category.icon,
                slug: category.slug,
              ),
              isSelected: selectedCategoryId == category.id,
              onTap: () => onSelected(category.id),
            ),
          ],
        ],
      ),
    );
  }
}

class _CategoryTabChip extends StatelessWidget {
  const _CategoryTabChip({
    required this.chipKey,
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final Key chipKey;
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bgColor = isSelected ? colorScheme.primary : colorScheme.surface;
    final fgColor = isSelected ? colorScheme.onPrimary : colorScheme.onSurface;
    final borderColor =
        isSelected ? colorScheme.primary : colorScheme.outline;

    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Kategori $label',
      child: Material(
        color: bgColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9999),
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: chipKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(9999),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  ExcludeSemantics(
                    child: Icon(icon, size: 18, color: fgColor),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: fgColor,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
