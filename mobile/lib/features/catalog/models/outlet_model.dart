/// Storefront outlet entity matching `/api/v1/outlets` and `/outlets/{id}/menus`.
class OutletModel {
  const OutletModel({
    required this.id,
    required this.code,
    required this.name,
    required this.locationDetail,
    this.openTime = '07:00:00',
    this.closeTime = '17:00:00',
    required this.isOpenNow,
  })  : _hasExplicitOpenTime = true,
        _hasExplicitCloseTime = true;

  const OutletModel._internal({
    required this.id,
    required this.code,
    required this.name,
    required this.locationDetail,
    required this.openTime,
    required this.closeTime,
    required this.isOpenNow,
    required this._hasExplicitOpenTime,
    required this._hasExplicitCloseTime,
  });

  factory OutletModel.fromJson(Map<String, dynamic> json) {
    final rawOpenTime = (json['open_time'] as String?)?.trim();
    final rawCloseTime = (json['close_time'] as String?)?.trim();
    final hasOpen = rawOpenTime != null && rawOpenTime.isNotEmpty;
    final hasClose = rawCloseTime != null && rawCloseTime.isNotEmpty;

    return OutletModel._internal(
      id: (json['id'] as num).toInt(),
      code: (json['code'] as String? ?? '').trim(),
      name: (json['name'] as String? ?? '').trim(),
      locationDetail: (json['location_detail'] as String? ?? '').trim(),
      openTime: hasOpen ? rawOpenTime : '07:00:00',
      closeTime: hasClose ? rawCloseTime : '17:00:00',
      isOpenNow: (json['is_open_now'] as bool?) ??
          (json['is_active'] as bool?) ??
          true,
      hasExplicitOpenTime: hasOpen,
      hasExplicitCloseTime: hasClose,
    );
  }

  final int id;
  final String code;
  final String name;
  final String locationDetail;
  final String openTime;
  final String closeTime;
  final bool isOpenNow;
  final bool _hasExplicitOpenTime;
  final bool _hasExplicitCloseTime;

  /// Operating hours formatted for display, e.g. `07.00–17.00 WIB`.
  String get formattedOperatingHours {
    return '${_formatTimePart(openTime)}–${_formatTimePart(closeTime)} WIB';
  }

  /// Merges fresh status/identity fields from a partial payload (such as
  /// `GET /outlets/{id}/menus`) while preserving richer metadata when absent.
  OutletModel mergeWith(OutletModel partial) {
    return OutletModel._internal(
      id: partial.id,
      code: partial.code.isNotEmpty ? partial.code : code,
      name: partial.name.isNotEmpty ? partial.name : name,
      locationDetail: partial.locationDetail.isNotEmpty
          ? partial.locationDetail
          : locationDetail,
      openTime: partial._hasExplicitOpenTime ? partial.openTime : openTime,
      closeTime: partial._hasExplicitCloseTime ? partial.closeTime : closeTime,
      isOpenNow: partial.isOpenNow,
      hasExplicitOpenTime:
          partial._hasExplicitOpenTime || _hasExplicitOpenTime,
      hasExplicitCloseTime:
          partial._hasExplicitCloseTime || _hasExplicitCloseTime,
    );
  }

  OutletModel copyWith({
    int? id,
    String? code,
    String? name,
    String? locationDetail,
    String? openTime,
    String? closeTime,
    bool? isOpenNow,
  }) {
    return OutletModel(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      locationDetail: locationDetail ?? this.locationDetail,
      openTime: openTime ?? this.openTime,
      closeTime: closeTime ?? this.closeTime,
      isOpenNow: isOpenNow ?? this.isOpenNow,
    );
  }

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
        (other is OutletModel &&
            other.id == id &&
            other.code == code &&
            other.name == name &&
            other.locationDetail == locationDetail &&
            other.openTime == openTime &&
            other.closeTime == closeTime &&
            other.isOpenNow == isOpenNow);
  }

  @override
  int get hashCode => Object.hash(
        id,
        code,
        name,
        locationDetail,
        openTime,
        closeTime,
        isOpenNow,
      );
}
