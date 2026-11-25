import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';

/// Semantic classification for checkout failures returned by `POST /api/v1/orders`.
enum CheckoutFailureKind {
  outletClosed,
  menuUnavailable,
  maxQuantityExceeded,
  activeOrderLimitReached,
  phoneNumberRequired,
  pickupDateInvalid,
  resourceNotFound,
  validationError,
  networkError,
  unknown,
}

/// Structured checkout failure carrying parsed business error metadata (`BR-03`, `BR-04`, `BR-07`).
@immutable
class CheckoutError {
  const CheckoutError({
    required this.kind,
    required this.code,
    required this.message,
    this.unavailableMenuIds = const <int>{},
    this.unavailableMenuNames = const <String>[],
    this.violatedMenuIds = const <int>{},
    this.operatingHoursHint,
  });

  factory CheckoutError.fromApiException(ApiException error) {
    final normalizedCode = error.code.trim().toUpperCase();
    final detailsMap =
        error.details is Map<String, dynamic> ? error.details as Map<String, dynamic> : null;

    final unavailableIds = <int>{};
    final unavailableNames = <String>[];
    final violatedIds = <int>{};
    String? operatingHoursHint;

    if (detailsMap != null) {
      final rawUnavailable = detailsMap['unavailable_menus'];
      if (rawUnavailable is List<dynamic>) {
        for (final entry in rawUnavailable.whereType<Map<String, dynamic>>()) {
          final menuId = (entry['menu_id'] as num?)?.toInt();
          if (menuId != null) {
            unavailableIds.add(menuId);
          }
          final name = (entry['name'] as String?)?.trim();
          if (name != null && name.isNotEmpty) {
            unavailableNames.add(name);
          }
        }
      }

      final rawViolations = detailsMap['violations'];
      if (rawViolations is List<dynamic>) {
        for (final entry in rawViolations.whereType<Map<String, dynamic>>()) {
          final menuId = (entry['menu_id'] as num?)?.toInt();
          if (menuId != null) {
            violatedIds.add(menuId);
          }
        }
      }

      final openTime = (detailsMap['open_time'] as String?)?.trim();
      final closeTime = (detailsMap['close_time'] as String?)?.trim();
      if (openTime != null &&
          openTime.isNotEmpty &&
          closeTime != null &&
          closeTime.isNotEmpty) {
        operatingHoursHint =
            '${_formatTimePart(openTime)}–${_formatTimePart(closeTime)} WIB';
      }
    }

    final CheckoutFailureKind kind;
    switch (normalizedCode) {
      case 'OUTLET_CLOSED':
        kind = CheckoutFailureKind.outletClosed;
      case 'MENU_UNAVAILABLE':
        kind = CheckoutFailureKind.menuUnavailable;
      case 'MAX_QUANTITY_EXCEEDED':
        kind = CheckoutFailureKind.maxQuantityExceeded;
      case 'ACTIVE_ORDER_LIMIT_REACHED':
        kind = CheckoutFailureKind.activeOrderLimitReached;
      case 'PHONE_NUMBER_REQUIRED':
        kind = CheckoutFailureKind.phoneNumberRequired;
      case 'PICKUP_DATE_INVALID':
        kind = CheckoutFailureKind.pickupDateInvalid;
      case 'RESOURCE_NOT_FOUND':
        kind = CheckoutFailureKind.resourceNotFound;
      case 'VALIDATION_ERROR':
        kind = CheckoutFailureKind.validationError;
      case 'NETWORK_ERROR':
        kind = CheckoutFailureKind.networkError;
      default:
        kind = CheckoutFailureKind.unknown;
    }

    return CheckoutError(
      kind: kind,
      code: normalizedCode,
      message: error.message,
      unavailableMenuIds: Set<int>.unmodifiable(unavailableIds),
      unavailableMenuNames: List<String>.unmodifiable(unavailableNames),
      violatedMenuIds: Set<int>.unmodifiable(violatedIds),
      operatingHoursHint: operatingHoursHint,
    );
  }

  final CheckoutFailureKind kind;
  final String code;
  final String message;
  final Set<int> unavailableMenuIds;
  final List<String> unavailableMenuNames;
  final Set<int> violatedMenuIds;
  final String? operatingHoursHint;

  String get title {
    switch (kind) {
      case CheckoutFailureKind.outletClosed:
        return 'Outlet Sedang Tutup';
      case CheckoutFailureKind.menuUnavailable:
        return 'Sebagian Menu Sedang Habis';
      case CheckoutFailureKind.maxQuantityExceeded:
        return 'Batas Porsi Terlampaui';
      case CheckoutFailureKind.activeOrderLimitReached:
        return 'Batas Pesanan Aktif Tercapai';
      case CheckoutFailureKind.phoneNumberRequired:
        return 'Nomor HP Belum Terdaftar';
      case CheckoutFailureKind.pickupDateInvalid:
        return 'Tanggal Pengambilan Tidak Valid';
      case CheckoutFailureKind.resourceNotFound:
        return 'Outlet atau Menu Tidak Ditemukan';
      case CheckoutFailureKind.validationError:
        return 'Data Pesanan Belum Sesuai';
      case CheckoutFailureKind.networkError:
        return 'Koneksi Bermasalah';
      case CheckoutFailureKind.unknown:
        return 'Pesanan Belum Dapat Diproses';
    }
  }

  bool get isRetryable =>
      kind == CheckoutFailureKind.networkError ||
      kind == CheckoutFailureKind.unknown;

  static String _formatTimePart(String raw) {
    final parts = raw.split(':');
    if (parts.length >= 2) {
      final hour = parts[0].padLeft(2, '0');
      final minute = parts[1].padLeft(2, '0');
      return '$hour.$minute';
    }
    return raw;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CheckoutError &&
            other.kind == kind &&
            other.code == code &&
            other.message == message &&
            setEquals(other.unavailableMenuIds, unavailableMenuIds) &&
            listEquals(other.unavailableMenuNames, unavailableMenuNames) &&
            setEquals(other.violatedMenuIds, violatedMenuIds) &&
            other.operatingHoursHint == operatingHoursHint);
  }

  @override
  int get hashCode => Object.hash(
        kind,
        code,
        message,
        Object.hashAllUnordered(unavailableMenuIds),
        Object.hashAll(unavailableMenuNames),
        Object.hashAllUnordered(violatedMenuIds),
        operatingHoursHint,
      );
}
