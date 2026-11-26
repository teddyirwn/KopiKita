import 'package:flutter/foundation.dart';

import '../../catalog/models/menu_model.dart';

/// Immutable cart line item representing a menu and its ordered quantity (`BR-03`).
@immutable
class CartItemModel {
  const CartItemModel({
    required this.menu,
    required this.quantity,
  }) : assert(
          quantity >= 1 && quantity <= maxQuantityPerMenu,
          'Quantity must be between 1 and $maxQuantityPerMenu.',
        );

  static const int maxQuantityPerMenu = 5;

  final MenuModel menu;
  final int quantity;

  int get subtotal => menu.basePrice * quantity;

  bool get isAtMaxQuantity => quantity >= maxQuantityPerMenu;

  CartItemModel copyWith({
    MenuModel? menu,
    int? quantity,
  }) {
    return CartItemModel(
      menu: menu ?? this.menu,
      quantity: quantity ?? this.quantity,
    );
  }

  /// Serializes this item to match `POST /api/v1/orders` item schema.
  Map<String, dynamic> toOrderItemJson() {
    return <String, dynamic>{
      'menu_id': menu.id,
      'quantity': quantity,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CartItemModel &&
            other.menu == menu &&
            other.quantity == quantity);
  }

  @override
  int get hashCode => Object.hash(menu, quantity);
}
