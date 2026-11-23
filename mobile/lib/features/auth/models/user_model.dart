/// Authenticated user entity matching KopiKita API `/auth/*` contract.
class UserModel {
  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phoneNumber,
    required this.role,
    this.outletId,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phoneNumber: json['phone_number'] as String?,
      role: json['role'] as String? ?? 'customer',
      outletId: (json['outlet_id'] as num?)?.toInt(),
    );
  }

  final int id;
  final String name;
  final String email;
  final String? phoneNumber;
  final String role;
  final int? outletId;

  bool get isCustomer => role == 'customer';

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'email': email,
      'phone_number': phoneNumber,
      'role': role,
      'outlet_id': outletId,
    };
  }
}
