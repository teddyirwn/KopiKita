import '../../../core/network/api_client.dart';
import '../../../core/network/api_response.dart';
import '../models/category_model.dart';
import '../models/menu_model.dart';
import '../models/outlet_model.dart';

/// Repository isolating outlet, category, and outlet-scoped menu API access.
class CatalogRepository {
  CatalogRepository({required this._apiClient});

  final ApiClient _apiClient;

  Future<ApiResponse<List<OutletModel>>> getOutlets({
    required String token,
  }) {
    return _apiClient.getOutlets(token);
  }

  Future<ApiResponse<List<CategoryModel>>> getCategories({
    required String token,
  }) {
    return _apiClient.getCategories(token);
  }

  Future<ApiResponse<OutletMenuCatalog>> getOutletMenus({
    required String token,
    required int outletId,
    int? categoryId,
    String? search,
  }) {
    return _apiClient.getOutletMenus(
      token: token,
      outletId: outletId,
      categoryId: categoryId,
      search: search,
    );
  }
}
