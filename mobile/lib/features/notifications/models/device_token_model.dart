import 'package:flutter/foundation.dart';

/// Immutable representation of a registered FCM device token returned by
/// `POST /api/v1/device-tokens`.
@immutable
class DeviceTokenModel {
  const DeviceTokenModel({
    required this.id,
    required this.platform,
    this.lastUsedAt,
  });

  factory DeviceTokenModel.fromJson(Map<String, dynamic> json) {
    final rawLastUsedAt = json['last_used_at'] as String?;
    return DeviceTokenModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      platform: (json['platform'] as String? ?? '').trim().toLowerCase(),
      lastUsedAt: (rawLastUsedAt != null && rawLastUsedAt.trim().isNotEmpty)
          ? rawLastUsedAt.trim()
          : null,
    );
  }

  final int id;
  final String platform;
  final String? lastUsedAt;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is DeviceTokenModel &&
        other.id == id &&
        other.platform == platform &&
        other.lastUsedAt == lastUsedAt;
  }

  @override
  int get hashCode => Object.hash(id, platform, lastUsedAt);
}
