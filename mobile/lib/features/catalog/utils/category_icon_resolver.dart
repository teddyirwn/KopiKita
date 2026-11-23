import 'package:flutter/widgets.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

/// Maps API category `icon` identifiers (and slugs as fallback) to Phosphor icons.
class CategoryIconResolver {
  const CategoryIconResolver._();

  static IconData resolve(String? iconName, {String? slug}) {
    final normalizedIcon = iconName?.trim().toLowerCase();
    if (normalizedIcon != null && normalizedIcon.isNotEmpty) {
      switch (normalizedIcon) {
        case 'coffee':
          return PhosphorIconsRegular.coffee;
        case 'coffee-bean':
        case 'coffee_bean':
        case 'bean':
          return PhosphorIconsRegular.coffeeBean;
        case 'cup-soda':
        case 'cup_soda':
        case 'drink':
        case 'beverage':
          return PhosphorIconsRegular.pintGlass;
        case 'croissant':
        case 'bread':
        case 'bakery':
        case 'pastry':
          return PhosphorIconsRegular.bread;
        case 'tea':
        case 'leaf':
          return PhosphorIconsRegular.teaBag;
        case 'cookie':
          return PhosphorIconsRegular.cookie;
        case 'cake':
          return PhosphorIconsRegular.cake;
        case 'sandwich':
        case 'utensils':
          return PhosphorIconsRegular.forkKnife;
      }
    }

    switch (slug?.trim().toLowerCase()) {
      case 'kopi-klasik':
        return PhosphorIconsRegular.coffeeBean;
      case 'non-kopi':
        return PhosphorIconsRegular.pintGlass;
      case 'roti-camilan':
        return PhosphorIconsRegular.bread;
      default:
        return PhosphorIconsRegular.coffee;
    }
  }
}
