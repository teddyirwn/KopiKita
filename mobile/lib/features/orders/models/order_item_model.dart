import 'package:flutter/foundation.dart';

/// Immutable order line item storing price and menu name snapshots (`BR-05`).
@immutable
class OrderItemModel {
  const OrderItemModel({
    this.id,
    required this.menuId,
    required this.menuNameSnapshot,
    required this.unitPriceSnapshot,
    required this.quantity,
    required this.subtotal,
  });

  /// Parses both OpenAPI/Mock (`menu_name_snapshot`, `unit_price_snapshot`)
  /// and Laravel `OrderItemResource` (`menu_name`, `unit_price`) payloads.
  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
    final rawName =
        json['menu_name_snapshot'] as String? ?? json['menu_name'] as String?;
    final unitPrice =
        ((json['unit_price_snapshot'] ?? json['unit_price']) as num?)?.toInt() ??
            0;
    final quantity = (json['quantity'] as num?)?.toInt() ?? 1;
    final subtotal =
        (json['subtotal'] as num?)?.toInt() ?? (unitPrice * quantity);

    return OrderItemModel(
      id: (json['id'] as num?)?.toInt(),
      menuId: (json['menu_id'] as num?)?.toInt() ?? 0,
      menuNameSnapshot: (rawName ?? '').trim(),
      unitPriceSnapshot: unitPrice,
      quantity: quantity,
      subtotal: subtotal,
    );
  }

  final int? id;
  final int menuId;
  final String menuNameSnapshot;
  final int unitPriceSnapshot;
  final int quantity;
  final int subtotal;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is OrderItemModel &&
            other.id == id &&
            other.menuId == menuId &&
            other.menuNameSnapshot == menuNameSnapshot &&
            other.unitPriceSnapshot == unitPriceSnapshot &&
            other.quantity == quantity &&
            other.subtotal == subtotal);
  }

  @override
  int get hashCode => Object.hash(
        id,
        menuId,
        menuNameSnapshot,
        unitPriceSnapshot,
        quantity,
        subtotal,
      );
}
