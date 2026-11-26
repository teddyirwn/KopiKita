import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/api_response.dart';
import '../data/catalog_repository.dart';
import '../models/category_model.dart';
import '../models/menu_model.dart';
import '../models/outlet_model.dart';

/// ViewModel managing outlet selection, 4-category tabs, debounced search,
/// and outlet-scoped 12-menu catalog state.
class CatalogController extends ChangeNotifier {
  CatalogController({
    required this._repository,
    required this._tokenProvider,
    required this._onUnauthorized,
    this._onServerTimeUpdated,
    this._searchDebounceDuration = const Duration(milliseconds: 300),
  });

  final CatalogRepository _repository;
  final String? Function() _tokenProvider;
  final Future<void> Function([String? message]) _onUnauthorized;
  final void Function(String? serverTime)? _onServerTimeUpdated;
  final Duration _searchDebounceDuration;

  List<OutletModel> _outlets = const <OutletModel>[];
  List<CategoryModel> _categories = const <CategoryModel>[];
  OutletModel? _selectedOutlet;
  List<MenuModel> _menus = const <MenuModel>[];
  int? _selectedCategoryId;
  String _searchQuery = '';
  String? _serverTime;
  bool _isLoadingOutlets = false;
  bool _isLoadingMenus = false;
  String? _outletsError;
  String? _menusError;

  Timer? _searchDebounce;
  int _menuRequestSeq = 0;
  int _outletsRequestSeq = 0;
  bool _isDisposed = false;

  List<OutletModel> get outlets => List<OutletModel>.unmodifiable(_outlets);
  List<CategoryModel> get categories =>
      List<CategoryModel>.unmodifiable(_categories);
  OutletModel? get selectedOutlet => _selectedOutlet;
  List<MenuModel> get menus => List<MenuModel>.unmodifiable(_menus);
  int? get selectedCategoryId => _selectedCategoryId;
  String get searchQuery => _searchQuery;
  String? get serverTime => _serverTime;
  bool get isLoadingOutlets => _isLoadingOutlets;
  bool get isLoadingMenus => _isLoadingMenus;
  String? get outletsError => _outletsError;
  String? get menusError => _menusError;
  bool get hasActiveFilters =>
      _selectedCategoryId != null || _searchQuery.trim().isNotEmpty;
  int get unavailableCount =>
      _menus.where((menu) => !menu.isAvailable).length;

  Future<void> loadOutletsAndCategories({bool forceRefresh = false}) async {
    if (!forceRefresh &&
        (_isLoadingOutlets ||
            (_outlets.isNotEmpty &&
                _categories.isNotEmpty &&
                _outletsError == null))) {
      return;
    }

    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      return;
    }

    final requestSeq = ++_outletsRequestSeq;
    _isLoadingOutlets = true;
    _outletsError = null;
    _safeNotify();

    try {
      final results = await Future.wait<ApiResponse<dynamic>>(<Future<ApiResponse<dynamic>>>[
        _repository.getOutlets(token: token),
        _repository.getCategories(token: token),
      ]);

      if (requestSeq != _outletsRequestSeq || _isDisposed) {
        return;
      }

      final outletsResp = results[0] as ApiResponse<List<OutletModel>>;
      final categoriesResp = results[1] as ApiResponse<List<CategoryModel>>;

      _outlets = outletsResp.data;
      _categories = List<CategoryModel>.from(categoriesResp.data)
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

      if (_selectedOutlet != null) {
        final refreshed = _outlets
            .where((outlet) => outlet.id == _selectedOutlet!.id)
            .firstOrNull;
        if (refreshed != null) {
          _selectedOutlet = refreshed;
        }
      }

      _updateServerTime(
        outletsResp.rawServerTime ?? categoriesResp.rawServerTime,
      );
    } on ApiException catch (e) {
      if (requestSeq != _outletsRequestSeq || _isDisposed) {
        return;
      }
      if (e.statusCode == 401) {
        await _onUnauthorized(e.message);
        return;
      }
      _outletsError = e.message;
    } catch (_) {
      if (requestSeq != _outletsRequestSeq || _isDisposed) {
        return;
      }
      _outletsError = 'Gagal memuat daftar outlet dan kategori.';
    } finally {
      if (requestSeq == _outletsRequestSeq && !_isDisposed) {
        _isLoadingOutlets = false;
        _safeNotify();
      }
    }
  }

  Future<void> selectOutlet(
    OutletModel outlet, {
    bool resetFilters = true,
  }) async {
    _searchDebounce?.cancel();
    _selectedOutlet = outlet;
    if (resetFilters) {
      _selectedCategoryId = null;
      _searchQuery = '';
    }
    _menus = const <MenuModel>[];
    _menusError = null;
    _safeNotify();

    await loadMenusForSelectedOutlet();
  }

  Future<void> loadMenusForSelectedOutlet() async {
    final outlet = _selectedOutlet;
    if (outlet == null) {
      return;
    }

    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      return;
    }

    final requestSeq = ++_menuRequestSeq;
    _isLoadingMenus = true;
    _menusError = null;
    _safeNotify();

    try {
      final response = await _repository.getOutletMenus(
        token: token,
        outletId: outlet.id,
        categoryId: _selectedCategoryId,
        search: _searchQuery,
      );

      if (requestSeq != _menuRequestSeq || _isDisposed) {
        return;
      }

      final catalog = response.data;
      _menus = catalog.menus;

      if (_selectedOutlet != null && _selectedOutlet!.id == catalog.outlet.id) {
        final mergedOutlet = _selectedOutlet!.mergeWith(catalog.outlet);
        _selectedOutlet = mergedOutlet;
        _outlets = _outlets
            .map(
              (item) => item.id == mergedOutlet.id
                  ? item.mergeWith(catalog.outlet)
                  : item,
            )
            .toList(growable: false);
      }

      _updateServerTime(response.rawServerTime);
    } on ApiException catch (e) {
      if (requestSeq != _menuRequestSeq || _isDisposed) {
        return;
      }
      if (e.statusCode == 401) {
        await _onUnauthorized(e.message);
        return;
      }
      _menusError = e.message;
    } catch (_) {
      if (requestSeq != _menuRequestSeq || _isDisposed) {
        return;
      }
      _menusError = 'Gagal memuat katalog menu outlet.';
    } finally {
      if (requestSeq == _menuRequestSeq && !_isDisposed) {
        _isLoadingMenus = false;
        _safeNotify();
      }
    }
  }

  Future<void> selectCategory(int? categoryId) async {
    final hadPendingSearch = _searchDebounce?.isActive ?? false;
    _searchDebounce?.cancel();
    if (_selectedCategoryId == categoryId &&
        _menusError == null &&
        !hadPendingSearch) {
      return;
    }
    _selectedCategoryId = categoryId;
    _safeNotify();
    await loadMenusForSelectedOutlet();
  }

  void onSearchChanged(String query) {
    _searchQuery = query;
    _safeNotify();

    _searchDebounce?.cancel();
    _searchDebounce = Timer(_searchDebounceDuration, () {
      if (!_isDisposed) {
        loadMenusForSelectedOutlet();
      }
    });
  }

  Future<void> submitSearchImmediately(String query) async {
    _searchDebounce?.cancel();
    _searchQuery = query;
    _safeNotify();
    await loadMenusForSelectedOutlet();
  }

  Future<void> clearFilters() async {
    _searchDebounce?.cancel();
    _selectedCategoryId = null;
    _searchQuery = '';
    _safeNotify();
    await loadMenusForSelectedOutlet();
  }

  Future<void> refreshCatalog() async {
    await Future.wait<void>(<Future<void>>[
      loadOutletsAndCategories(forceRefresh: true),
      if (_selectedOutlet != null) loadMenusForSelectedOutlet(),
    ]);
  }

  /// Fetches fresh menus and outlet status for [outletId] without altering
  /// active catalog filters when [outletId] differs from [selectedOutlet].
  Future<OutletMenuCatalog?> fetchMenusForOutlet(int outletId) async {
    if (_isDisposed) {
      return null;
    }

    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      return null;
    }

    try {
      final response = await _repository.getOutletMenus(
        token: token,
        outletId: outletId,
      );

      if (_isDisposed) {
        return null;
      }

      final catalog = response.data;
      _outlets = _outlets
          .map(
            (item) => item.id == catalog.outlet.id
                ? item.mergeWith(catalog.outlet)
                : item,
          )
          .toList(growable: false);

      if (_selectedOutlet != null && _selectedOutlet!.id == catalog.outlet.id) {
        _selectedOutlet = _selectedOutlet!.mergeWith(catalog.outlet);
        if (!hasActiveFilters) {
          _menus = catalog.menus;
        }
      }

      _updateServerTime(response.rawServerTime);
      _safeNotify();
      return catalog;
    } on ApiException catch (e) {
      if (_isDisposed) {
        return null;
      }
      if (e.statusCode == 401) {
        await _onUnauthorized(e.message);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  void reset() {
    _searchDebounce?.cancel();
    _menuRequestSeq++;
    _outletsRequestSeq++;
    _outlets = const <OutletModel>[];
    _categories = const <CategoryModel>[];
    _selectedOutlet = null;
    _menus = const <MenuModel>[];
    _selectedCategoryId = null;
    _searchQuery = '';
    _serverTime = null;
    _isLoadingOutlets = false;
    _isLoadingMenus = false;
    _outletsError = null;
    _menusError = null;
    _safeNotify();
  }

  void _updateServerTime(String? rawServerTime) {
    if (rawServerTime == null || rawServerTime.isEmpty) {
      return;
    }
    _serverTime = rawServerTime;
    _onServerTimeUpdated?.call(rawServerTime);
  }

  void _safeNotify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _searchDebounce?.cancel();
    super.dispose();
  }
}
