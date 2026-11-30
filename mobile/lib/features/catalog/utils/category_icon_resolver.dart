import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Maps API category `icon` identifiers (and slugs as fallback) to Lucide icons.
class CategoryIconResolver {
  const CategoryIconResolver._();

  static IconData resolve(String? iconName, {String? slug}) {
    final normalizedIcon = iconName?.trim().toLowerCase();
    if (normalizedIcon != null && normalizedIcon.isNotEmpty) {
      switch (normalizedIcon) {
        case 'coffee':
          return LucideIcons.coffee;
        case 'coffee-bean':
        case 'coffee_bean':
        case 'bean':
          return LucideIcons.bean;
        case 'cup-soda':
        case 'cup_soda':
        case 'drink':
        case 'beverage':
          return LucideIcons.cupSoda;
        case 'milk':
          return LucideIcons.milk;
        case 'egg-fried':
        case 'egg_fried':
          return LucideIcons.eggFried;
        case 'croissant':
        case 'bread':
        case 'bakery':
        case 'pastry':
          return LucideIcons.croissant;
        case 'sandwich':
          return LucideIcons.sandwich;
        case 'cake-slice':
        case 'cake_slice':
        case 'cake':
          return LucideIcons.cakeSlice;
        case 'cookie':
          return LucideIcons.cookie;
        case 'donut':
          return LucideIcons.donut;
        case 'ice-cream-cone':
        case 'ice_cream_cone':
          return LucideIcons.iceCreamCone;
        case 'salad':
          return LucideIcons.salad;
        case 'soup':
          return LucideIcons.soup;
        case 'glass-water':
        case 'glass_water':
          return LucideIcons.glassWater;
        case 'leaf':
        case 'tea':
          return LucideIcons.leaf;
        case 'flame':
          return LucideIcons.flame;
        case 'utensils':
          return LucideIcons.utensils;
      }
    }

    switch (slug?.trim().toLowerCase()) {
      case 'kopi-klasik':
        return LucideIcons.bean;
      case 'non-kopi':
        return LucideIcons.cupSoda;
      case 'roti-camilan':
        return LucideIcons.croissant;
      default:
        return LucideIcons.coffee;
    }
  }
}
