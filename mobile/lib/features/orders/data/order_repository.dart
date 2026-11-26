import '../../../core/network/api_client.dart';
import '../../../core/network/api_response.dart';
import '../models/order_model.dart';

/// Repository isolating customer order API access (`/api/v1/orders`).
class OrderRepository {
  OrderRepository({required this._apiClient});

  final ApiClient _apiClient;

  Future<ApiResponse<List<OrderModel>>> getOrders({
    required String token,
    String? scope,
  }) {
    return _apiClient.getOrders(token: token, scope: scope);
  }

  Future<ApiResponse<OrderModel>> getOrderDetail({
    required String token,
    required int orderId,
  }) {
    return _apiClient.getOrderDetail(token: token, orderId: orderId);
  }

  Future<ApiResponse<OrderModel>> createOrder({
    required String token,
    required Map<String, dynamic> payload,
    String? mockScenarioOverride,
  }) {
    return _apiClient.createOrder(
      token: token,
      payload: payload,
      mockScenarioOverride: mockScenarioOverride,
    );
  }

  Future<ApiResponse<OrderModel>> cancelOrder({
    required String token,
    required int orderId,
    required String cancelReason,
    String? mockScenarioOverride,
  }) {
    return _apiClient.cancelOrder(
      token: token,
      orderId: orderId,
      cancelReason: cancelReason,
      mockScenarioOverride: mockScenarioOverride,
    );
  }
}
