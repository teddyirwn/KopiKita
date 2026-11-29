import 'dart:typed_data';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_response.dart';
import '../../auth/models/user_model.dart';

/// Repository encapsulating `/profile*` endpoints for `AccountController`.
class AccountRepository {
  AccountRepository({required this._apiClient});

  final ApiClient _apiClient;

  Future<ApiResponse<UserModel>> updateProfile({
    required String token,
    required String name,
    required String email,
    required String phoneNumber,
  }) {
    return _apiClient.updateProfile(
      token: token,
      name: name,
      email: email,
      phoneNumber: phoneNumber,
    );
  }

  Future<ApiResponse<UserModel>> uploadProfilePhoto({
    required String token,
    required Uint8List bytes,
    required String filename,
  }) {
    return _apiClient.uploadProfilePhoto(
      token: token,
      bytes: bytes,
      filename: filename,
    );
  }

  Future<ApiResponse<UserModel>> deleteProfilePhoto({required String token}) {
    return _apiClient.deleteProfilePhoto(token: token);
  }

  Future<ApiResponse<void>> changePassword({
    required String token,
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  }) {
    return _apiClient.changePassword(
      token: token,
      currentPassword: currentPassword,
      password: password,
      passwordConfirmation: passwordConfirmation,
    );
  }
}
