import '../../../core/network/api_client.dart';
import '../../../core/network/api_response.dart';
import '../models/device_token_model.dart';

/// Repository encapsulating customer FCM device token lifecycle endpoints
/// (`POST /api/v1/device-tokens` and `DELETE /api/v1/device-tokens`).
class DeviceTokenRepository {
  DeviceTokenRepository({required this._apiClient});

  final ApiClient _apiClient;

  Future<ApiResponse<DeviceTokenModel>> registerDeviceToken({
    required String token,
    required String deviceToken,
    required String platform,
  }) {
    return _apiClient.registerDeviceToken(
      token: token,
      deviceToken: deviceToken,
      platform: platform,
    );
  }

  Future<ApiResponse<void>> unregisterDeviceToken({
    required String token,
    required String deviceToken,
  }) {
    return _apiClient.unregisterDeviceToken(
      token: token,
      deviceToken: deviceToken,
    );
  }
}
