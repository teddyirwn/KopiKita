import 'package:flutter/foundation.dart';

import 'order_item_model.dart';
import 'order_status.dart';

/// Compact outlet metadata embedded in order API payloads.
@immutable
class OrderOutletSummary {
  const OrderOutletSummary({
    required this.id,
    required this.code,
    required this.name,
    this.locationDetail = '',
  });

  factory OrderOutletSummary.fromJson(Map<String, dynamic> json) {
    return OrderOutletSummary(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: (json['code'] as String? ?? '').trim(),
      name: (json['name'] as String? ?? '').trim(),
      locationDetail: (json['location_detail'] as String? ?? '').trim(),
    );
  }

  final int id;
  final String code;
  final String name;
  final String locationDetail;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is OrderOutletSummary &&
            other.id == id &&
            other.code == code &&
            other.name == name &&
            other.locationDetail == locationDetail);
  }

  @override
  int get hashCode => Object.hash(id, code, name, locationDetail);
}

/// Customer pre-order entity returned by `/api/v1/orders` endpoints (`BR-01`–`BR-06`).
@immutable
class OrderModel {
  const OrderModel({
    required this.id,
    required this.outletId,
    required this.outlet,
    required this.pickupCode,
    required this.pickupDate,
    required this.status,
    required this.totalAmount,
    this.customerNote,
    this.cancelReason,
    this.cancelledAt,
    required this.createdAt,
    required this.items,
  });

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final rawOutlet = json['outlet'];
    final rawOutletId = (json['outlet_id'] as num?)?.toInt();
    final OrderOutletSummary outlet;
    if (rawOutlet is Map<String, dynamic>) {
      outlet = OrderOutletSummary.fromJson(rawOutlet);
    } else {
      outlet = OrderOutletSummary(
        id: rawOutletId ?? 0,
        code: '',
        name: 'Outlet KopiKita',
      );
    }

    final rawItems = json['items'];
    final parsedItems = rawItems is List<dynamic>
        ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(OrderItemModel.fromJson)
              .toList(growable: false)
        : const <OrderItemModel>[];

    final computedTotal = parsedItems.fold<int>(
      0,
      (sum, item) => sum + item.subtotal,
    );

    final rawNote = (json['customer_note'] as String?)?.trim();
    final rawCancelReason = (json['cancel_reason'] as String?)?.trim();
    final rawCancelledAt = (json['cancelled_at'] as String?)?.trim();

    return OrderModel(
      id: (json['id'] as num).toInt(),
      outletId: rawOutletId ?? outlet.id,
      outlet: outlet,
      pickupCode: (json['pickup_code'] as String? ?? '').trim().toUpperCase(),
      pickupDate: (json['pickup_date'] as String? ?? '').trim(),
      status: OrderStatus.fromApi(json['status'] as String?),
      totalAmount: (json['total_amount'] as num?)?.toInt() ?? computedTotal,
      customerNote: (rawNote == null || rawNote.isEmpty) ? null : rawNote,
      cancelReason: (rawCancelReason == null || rawCancelReason.isEmpty)
          ? null
          : rawCancelReason,
      cancelledAt: (rawCancelledAt == null || rawCancelledAt.isEmpty)
          ? null
          : rawCancelledAt,
      createdAt: (json['created_at'] as String? ?? '').trim(),
      items: List<OrderItemModel>.unmodifiable(parsedItems),
    );
  }

  final int id;
  final int outletId;
  final OrderOutletSummary outlet;
  final String pickupCode;
  final String pickupDate;
  final OrderStatus status;
  final int totalAmount;
  final String? customerNote;
  final String? cancelReason;
  final String? cancelledAt;
  final String createdAt;
  final List<OrderItemModel> items;

  int get totalQuantity =>
      items.fold<int>(0, (sum, item) => sum + item.quantity);

  OrderModel copyWith({
    int? id,
    int? outletId,
    OrderOutletSummary? outlet,
    String? pickupCode,
    String? pickupDate,
    OrderStatus? status,
    int? totalAmount,
    String? customerNote,
    String? cancelReason,
    String? cancelledAt,
    String? createdAt,
    List<OrderItemModel>? items,
  }) {
    return OrderModel(
      id: id ?? this.id,
      outletId: outletId ?? this.outletId,
      outlet: outlet ?? this.outlet,
      pickupCode: pickupCode ?? this.pickupCode,
      pickupDate: pickupDate ?? this.pickupDate,
      status: status ?? this.status,
      totalAmount: totalAmount ?? this.totalAmount,
      customerNote: customerNote ?? this.customerNote,
      cancelReason: cancelReason ?? this.cancelReason,
      cancelledAt: cancelledAt ?? this.cancelledAt,
      createdAt: createdAt ?? this.createdAt,
      items: items ?? this.items,
    );
  }

  static const List<String> _indonesianMonths = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  /// Formats [createdAt] in `Asia/Jakarta` (`UTC+7`) as e.g. `24 Nov 2026, 08.05 WIB`.
  String get formattedCreatedAtWib => _formatWib(
    createdAt,
    fallback: pickupDate.isNotEmpty ? pickupDate : createdAt,
  );

  /// Formats [cancelledAt] in `Asia/Jakarta` (`UTC+7`), or `null` if not cancelled.
  String? get formattedCancelledAtWib {
    final raw = cancelledAt;
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return _formatWib(raw, fallback: raw);
  }

  static String _formatWib(String raw, {required String fallback}) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) {
      return fallback;
    }
    final wib = parsed.toUtc().add(const Duration(hours: 7));
    final month = _indonesianMonths[wib.month - 1];
    final hour = wib.hour.toString().padLeft(2, '0');
    final minute = wib.minute.toString().padLeft(2, '0');
    return '${wib.day} $month ${wib.year}, $hour.$minute WIB';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is OrderModel &&
            other.id == id &&
            other.outletId == outletId &&
            other.outlet == outlet &&
            other.pickupCode == pickupCode &&
            other.pickupDate == pickupDate &&
            other.status == status &&
            other.totalAmount == totalAmount &&
            other.customerNote == customerNote &&
            other.cancelReason == cancelReason &&
            other.cancelledAt == cancelledAt &&
            other.createdAt == createdAt &&
            listEquals(other.items, items));
  }

  @override
  int get hashCode => Object.hash(
    id,
    outletId,
    outlet,
    pickupCode,
    pickupDate,
    status,
    totalAmount,
    customerNote,
    cancelReason,
    cancelledAt,
    createdAt,
    Object.hashAll(items),
  );
}
