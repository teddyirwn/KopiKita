import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../cart/controllers/cart_controller.dart';
import '../../catalog/controllers/catalog_controller.dart';
import '../data/order_repository.dart';
import '../models/checkout_error.dart';
import '../models/order_model.dart';

/// ViewModel orchestrating `POST /api/v1/orders` checkout, active orders list
/// (`GET /api/v1/orders`), and business-rule error recovery (`BR-03`, `BR-04`, `BR-07`).
class OrderController extends ChangeNotifier {
  OrderController({
    required this._repository,
    required this._tokenProvider,
    required this._onUnauthorized,
    this._onServerTimeUpdated,
  });

  final OrderRepository _repository;
  final String? Function() _tokenProvider;
  final Future<void> Function([String? message]) _onUnauthorized;
  final void Function(String? serverTime)? _onServerTimeUpdated;

  bool _isSubmitting = false;
  bool _isLoadingActiveOrders = false;
  bool _hasLoadedActiveOrders = false;
  String? _activeOrdersError;
  CheckoutError? _lastCheckoutError;
  OrderModel? _latestOrder;
  final List<OrderModel> _activeOrders = <OrderModel>[];
  final List<OrderModel> _sessionOrders = <OrderModel>[];
  int _activeOrdersRequestSeq = 0;
  bool _isDisposed = false;

  bool get isSubmitting => _isSubmitting;
  bool get isLoadingActiveOrders => _isLoadingActiveOrders;
  String? get activeOrdersError => _activeOrdersError;
  CheckoutError? get lastCheckoutError => _lastCheckoutError;
  OrderModel? get latestOrder => _latestOrder;
  OrderModel? get latestActiveOrder =>
      _activeOrders.isEmpty ? null : _activeOrders.first;
  List<OrderModel> get activeOrders =>
      List<OrderModel>.unmodifiable(_activeOrders);
  List<OrderModel> get sessionOrders =>
      List<OrderModel>.unmodifiable(_sessionOrders);

  Future<void> loadActiveOrders({bool forceRefresh = false}) async {
    if (_isDisposed) {
      return;
    }
    if (!forceRefresh &&
        (_isLoadingActiveOrders ||
            (_hasLoadedActiveOrders && _activeOrdersError == null))) {
      return;
    }

    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      return;
    }

    final requestSeq = ++_activeOrdersRequestSeq;
    _isLoadingActiveOrders = true;
    _activeOrdersError = null;
    _safeNotify();

    try {
      final response = await _repository.getOrders(
        token: token,
        scope: 'active',
      );
      if (requestSeq != _activeOrdersRequestSeq || _isDisposed) {
        return;
      }

      _onServerTimeUpdated?.call(response.rawServerTime);

      final dedupedActive = <int, OrderModel>{};
      final byId = <int, OrderModel>{};
      for (final order in response.data) {
        byId[order.id] = order;
        if (order.status.isActive) {
          dedupedActive[order.id] = order;
        }
      }

      final sortedActive = dedupedActive.values.toList(growable: false)
        ..sort(_compareOrdersNewestFirst);

      _activeOrders
        ..clear()
        ..addAll(sortedActive);
      _hasLoadedActiveOrders = true;

      if (_latestOrder != null) {
        final refreshedLatest = byId[_latestOrder!.id];
        if (refreshedLatest != null) {
          _latestOrder = refreshedLatest;
        }
      }
    } on ApiException catch (e) {
      if (requestSeq != _activeOrdersRequestSeq || _isDisposed) {
        return;
      }
      if (e.statusCode == 401) {
        await _onUnauthorized(e.message);
        return;
      }
      _activeOrdersError = e.message;
    } catch (_) {
      if (requestSeq != _activeOrdersRequestSeq || _isDisposed) {
        return;
      }
      _activeOrdersError = 'Gagal memuat daftar pesanan aktif.';
    } finally {
      if (requestSeq == _activeOrdersRequestSeq && !_isDisposed) {
        _isLoadingActiveOrders = false;
        _safeNotify();
      }
    }
  }

  void upsertOrder(OrderModel order) {
    _upsertOrderInList(_sessionOrders, order);
    if (_latestOrder == null || _latestOrder!.id == order.id) {
      _latestOrder = order;
    }

    _activeOrders.removeWhere((existing) => existing.id == order.id);
    if (order.status.isActive) {
      _activeOrders.insert(0, order);
      _activeOrders.sort(_compareOrdersNewestFirst);
    }
    _safeNotify();
  }

  Future<OrderModel?> submitCheckout({
    required CartController cartController,
    required CatalogController catalogController,
    String? mockScenarioOverride,
  }) async {
    if (_isSubmitting ||
        _isDisposed ||
        cartController.isEmpty ||
        cartController.outlet == null) {
      return null;
    }

    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      await _onUnauthorized();
      return null;
    }

    final cartOutletId = cartController.outlet!.id;
    final payload = cartController.toOrderRequestPayload();

    _isSubmitting = true;
    _lastCheckoutError = null;
    _safeNotify();

    try {
      final response = await _repository.createOrder(
        token: token,
        payload: payload,
        mockScenarioOverride: mockScenarioOverride,
      );

      if (_isDisposed) {
        return null;
      }

      _onServerTimeUpdated?.call(response.rawServerTime);
      final order = response.data;
      _latestOrder = order;
      _upsertOrderInList(_sessionOrders, order);
      _activeOrders.removeWhere((existing) => existing.id == order.id);
      if (order.status.isActive) {
        _activeOrders.insert(0, order);
        _activeOrders.sort(_compareOrdersNewestFirst);
      }
      _activeOrdersError = null;
      cartController.clear();
      return order;
    } on ApiException catch (e) {
      if (_isDisposed) {
        return null;
      }
      if (e.statusCode == 401) {
        await _onUnauthorized(e.message);
        return null;
      }

      final checkoutError = CheckoutError.fromApiException(e);
      _lastCheckoutError = checkoutError;

      if (checkoutError.kind == CheckoutFailureKind.outletClosed) {
        cartController.markOutletClosed();
        await catalogController.loadOutletsAndCategories(forceRefresh: true);
        if (!_isDisposed) {
          // Re-enforce closed state so a stale/mock GET /outlets payload cannot
          // flip the cart back to open after an authoritative OUTLET_CLOSED rejection.
          cartController.markOutletClosed();
        }
      } else if (checkoutError.kind == CheckoutFailureKind.menuUnavailable) {
        if (checkoutError.unavailableMenuIds.isNotEmpty) {
          cartController.markMenusUnavailable(checkoutError.unavailableMenuIds);
        } else {
          // Fallback for servers that return MENU_UNAVAILABLE without details.
          final fresh = await catalogController.fetchMenusForOutlet(
            cartOutletId,
          );
          if (fresh != null && !_isDisposed) {
            cartController.syncOutlet(fresh.outlet);
            cartController.syncMenusForOutlet(
              outletId: cartOutletId,
              menus: fresh.menus,
              markMissingAsUnavailable: true,
            );
          }
        }
      }
      return null;
    } catch (_) {
      if (_isDisposed) {
        return null;
      }
      _lastCheckoutError = const CheckoutError(
        kind: CheckoutFailureKind.unknown,
        code: 'UNKNOWN_ERROR',
        message: 'Terjadi kesalahan saat membuat pesanan. Silakan coba lagi.',
      );
      return null;
    } finally {
      if (!_isDisposed) {
        _isSubmitting = false;
        _safeNotify();
      }
    }
  }

  void clearCheckoutError({bool notify = true}) {
    if (_lastCheckoutError == null) {
      return;
    }
    _lastCheckoutError = null;
    if (notify) {
      _safeNotify();
    }
  }

  void reset() {
    _activeOrdersRequestSeq++;
    _isSubmitting = false;
    _isLoadingActiveOrders = false;
    _hasLoadedActiveOrders = false;
    _activeOrdersError = null;
    _lastCheckoutError = null;
    _latestOrder = null;
    _activeOrders.clear();
    _sessionOrders.clear();
    _safeNotify();
  }

  static void _upsertOrderInList(List<OrderModel> target, OrderModel order) {
    target.removeWhere((existing) => existing.id == order.id);
    target.insert(0, order);
  }

  static int _compareOrdersNewestFirst(OrderModel a, OrderModel b) {
    final parsedA = DateTime.tryParse(a.createdAt);
    final parsedB = DateTime.tryParse(b.createdAt);
    if (parsedA != null && parsedB != null) {
      final dateDiff = parsedB.compareTo(parsedA);
      if (dateDiff != 0) {
        return dateDiff;
      }
    }
    return b.id.compareTo(a.id);
  }

  void _safeNotify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
