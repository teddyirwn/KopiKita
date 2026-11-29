/// Authenticated user entity matching KopiKita API `/auth/*` and `/profile` contracts.
class UserModel {
  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phoneNumber,
    required this.role,
    this.outletId,
    this.profilePhotoUrl,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final rawPhotoUrl = (json['profile_photo_url'] as String?)?.trim();
    return UserModel(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phoneNumber: json['phone_number'] as String?,
      role: json['role'] as String? ?? 'customer',
      outletId: (json['outlet_id'] as num?)?.toInt(),
      profilePhotoUrl:
          rawPhotoUrl != null && rawPhotoUrl.isNotEmpty ? rawPhotoUrl : null,
    );
  }

  final int id;
  final String name;
  final String email;
  final String? phoneNumber;
  final String role;
  final int? outletId;
  final String? profilePhotoUrl;

  bool get isCustomer => role == 'customer';

  /// Returns 1–2 uppercase initials derived from [name] for avatar fallbacks.
  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList(growable: false);
    if (parts.isEmpty) {
      return '?';
    }
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    final first = parts.first.substring(0, 1).toUpperCase();
    final last = parts.last.substring(0, 1).toUpperCase();
    return '$first$last';
  }

  UserModel copyWith({
    String? name,
    String? email,
    String? phoneNumber,
    bool clearPhoneNumber = false,
    int? outletId,
    String? profilePhotoUrl,
    bool clearProfilePhotoUrl = false,
  }) {
    return UserModel(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      phoneNumber: clearPhoneNumber ? null : (phoneNumber ?? this.phoneNumber),
      role: role,
      outletId: outletId ?? this.outletId,
      profilePhotoUrl: clearProfilePhotoUrl
          ? null
          : (profilePhotoUrl ?? this.profilePhotoUrl),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'email': email,
      'phone_number': phoneNumber,
      'role': role,
      'outlet_id': outletId,
      'profile_photo_url': profilePhotoUrl,
    };
  }
}
