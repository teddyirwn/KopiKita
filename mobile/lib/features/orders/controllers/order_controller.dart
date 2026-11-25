import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../cart/controllers/cart_controller.dart';
import '../../catalog/controllers/catalog_controller.dart';
import '../data/order_repository.dart';
import '../models/checkout_error.dart';
import '../models/order_model.dart';

/// ViewModel orchestrating `POST /api/v1/orders` checkout, business-rule error
/// recovery (`BR-03`, `BR-04`, `BR-07`), and active session ticket state (`MOB-04`).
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
  CheckoutError? _lastCheckoutError;
  OrderModel? _latestOrder;
  final List<OrderModel> _sessionOrders = <OrderModel>[];
  bool _isDisposed = false;

  bool get isSubmitting => _isSubmitting;
  CheckoutError? get lastCheckoutError => _lastCheckoutError;
  OrderModel? get latestOrder => _latestOrder;
  List<OrderModel> get sessionOrders =>
      List<OrderModel>.unmodifiable(_sessionOrders);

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
      _sessionOrders.insert(0, order);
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
    _isSubmitting = false;
    _lastCheckoutError = null;
    _latestOrder = null;
    _sessionOrders.clear();
    _safeNotify();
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
