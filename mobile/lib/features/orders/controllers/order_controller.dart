import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../../cart/controllers/cart_controller.dart';
import '../../catalog/controllers/catalog_controller.dart';
import '../data/order_repository.dart';
import '../models/checkout_error.dart';
import '../models/order_model.dart';
import '../models/order_status.dart';

/// Structured outcome of a customer order cancellation request (`FR-M07`, `BR-01`).
@immutable
class CancelOrderResult {
  const CancelOrderResult({
    required this.isSuccess,
    required this.isConflict,
    required this.message,
    this.order,
  });

  final bool isSuccess;
  final bool isConflict;
  final String message;
  final OrderModel? order;
}

/// ViewModel orchestrating checkout (`POST /orders`), active & history lists
/// (`GET /orders`), live order polling (`GET /orders/{id}`), and cancellation
/// (`POST /orders/{id}/cancel`).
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
  bool _isFetchingActiveOrders = false;
  bool _hasLoadedActiveOrders = false;
  String? _activeOrdersError;
  bool _isLoadingHistoryOrders = false;
  bool _isFetchingHistoryOrders = false;
  bool _hasLoadedHistoryOrders = false;
  String? _historyOrdersError;
  int? _cancellingOrderId;
  CheckoutError? _lastCheckoutError;
  OrderModel? _latestOrder;
  final List<OrderModel> _activeOrders = <OrderModel>[];
  final List<OrderModel> _historyOrders = <OrderModel>[];
  final List<OrderModel> _sessionOrders = <OrderModel>[];
  int _activeOrdersRequestSeq = 0;
  int _historyOrdersRequestSeq = 0;
  final Map<int, int> _detailRequestSeq = <int, int>{};
  bool _isDisposed = false;

  bool get isSubmitting => _isSubmitting;
  bool get isLoadingActiveOrders => _isLoadingActiveOrders;
  String? get activeOrdersError => _activeOrdersError;
  bool get isLoadingHistoryOrders => _isLoadingHistoryOrders;
  String? get historyOrdersError => _historyOrdersError;
  CheckoutError? get lastCheckoutError => _lastCheckoutError;
  OrderModel? get latestOrder => _latestOrder;
  OrderModel? get latestActiveOrder =>
      _activeOrders.isEmpty ? null : _activeOrders.first;
  List<OrderModel> get activeOrders =>
      List<OrderModel>.unmodifiable(_activeOrders);
  List<OrderModel> get historyOrders =>
      List<OrderModel>.unmodifiable(_historyOrders);
  List<OrderModel> get sessionOrders =>
      List<OrderModel>.unmodifiable(_sessionOrders);

  bool isCancellingOrder(int orderId) => _cancellingOrderId == orderId;

  OrderModel? findOrderById(int orderId) {
    for (final order in _activeOrders) {
      if (order.id == orderId) {
        return order;
      }
    }
    for (final order in _historyOrders) {
      if (order.id == orderId) {
        return order;
      }
    }
    for (final order in _sessionOrders) {
      if (order.id == orderId) {
        return order;
      }
    }
    return null;
  }

  Future<void> loadActiveOrders({
    bool forceRefresh = false,
    bool silent = false,
  }) async {
    if (_isDisposed) {
      return;
    }
    if (silent && _isFetchingActiveOrders) {
      return;
    }
    if (!forceRefresh &&
        (_isFetchingActiveOrders ||
            (_hasLoadedActiveOrders && _activeOrdersError == null))) {
      return;
    }

    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      return;
    }

    final requestSeq = ++_activeOrdersRequestSeq;
    final previousActiveIds = _activeOrders.map((order) => order.id).toSet();
    _isFetchingActiveOrders = true;
    if (!silent) {
      _isLoadingActiveOrders = true;
      _activeOrdersError = null;
      _safeNotify();
    }

    var shouldNotify = !silent;
    var hadOrderLeaveActive = false;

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
      for (final incoming in response.data) {
        final existing = findOrderById(incoming.id);
        final resolved = (existing != null && _wouldRegressStatus(existing, incoming))
            ? existing
            : incoming;
        byId[resolved.id] = resolved;
        if (resolved.status.isActive) {
          dedupedActive[resolved.id] = resolved;
        }
      }

      final sortedActive = dedupedActive.values.toList(growable: false)
        ..sort(_compareOrdersNewestFirst);

      final newActiveIds = sortedActive.map((order) => order.id).toSet();
      hadOrderLeaveActive =
          previousActiveIds.any((id) => !newActiveIds.contains(id));

      final hasChanged = !listEquals(_activeOrders, sortedActive) ||
          _activeOrdersError != null ||
          !_hasLoadedActiveOrders;
      if (hasChanged) {
        shouldNotify = true;
      }

      _activeOrders
        ..clear()
        ..addAll(sortedActive);
      _hasLoadedActiveOrders = true;
      _activeOrdersError = null;

      if (_latestOrder != null) {
        final refreshedLatest = byId[_latestOrder!.id];
        if (refreshedLatest != null &&
            refreshedLatest != _latestOrder &&
            !_wouldRegressStatus(_latestOrder!, refreshedLatest)) {
          _latestOrder = refreshedLatest;
          shouldNotify = true;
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
      if (!silent || _activeOrders.isEmpty) {
        _activeOrdersError = e.message;
        shouldNotify = true;
      }
    } catch (_) {
      if (requestSeq != _activeOrdersRequestSeq || _isDisposed) {
        return;
      }
      if (!silent || _activeOrders.isEmpty) {
        _activeOrdersError = 'Gagal memuat daftar pesanan aktif.';
        shouldNotify = true;
      }
    } finally {
      if (requestSeq == _activeOrdersRequestSeq && !_isDisposed) {
        _isFetchingActiveOrders = false;
        _isLoadingActiveOrders = false;
        if (shouldNotify) {
          _safeNotify();
        }
      }
    }

    if (hadOrderLeaveActive && !_isDisposed) {
      unawaited(loadHistoryOrders(forceRefresh: true, silent: true));
    }
  }

  Future<void> loadHistoryOrders({
    bool forceRefresh = false,
    bool silent = false,
  }) async {
    if (_isDisposed) {
      return;
    }
    if (silent && _isFetchingHistoryOrders) {
      return;
    }
    if (!forceRefresh &&
        (_isFetchingHistoryOrders ||
            (_hasLoadedHistoryOrders && _historyOrdersError == null))) {
      return;
    }

    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      return;
    }

    final requestSeq = ++_historyOrdersRequestSeq;
    _isFetchingHistoryOrders = true;
    if (!silent) {
      _isLoadingHistoryOrders = true;
      _historyOrdersError = null;
      _safeNotify();
    }

    var shouldNotify = !silent;

    try {
      final response = await _repository.getOrders(
        token: token,
        scope: 'history',
      );
      if (requestSeq != _historyOrdersRequestSeq || _isDisposed) {
        return;
      }

      _onServerTimeUpdated?.call(response.rawServerTime);

      final dedupedHistory = <int, OrderModel>{};
      for (final order in response.data) {
        if (order.status.isTerminal) {
          dedupedHistory[order.id] = order;
        }
      }

      final sortedHistory = dedupedHistory.values.toList(growable: false)
        ..sort(_compareOrdersNewestFirst);

      final hasChanged = !listEquals(_historyOrders, sortedHistory) ||
          _historyOrdersError != null ||
          !_hasLoadedHistoryOrders;
      if (hasChanged) {
        shouldNotify = true;
      }

      _historyOrders
        ..clear()
        ..addAll(sortedHistory);
      _hasLoadedHistoryOrders = true;
      _historyOrdersError = null;
    } on ApiException catch (e) {
      if (requestSeq != _historyOrdersRequestSeq || _isDisposed) {
        return;
      }
      if (e.statusCode == 401) {
        await _onUnauthorized(e.message);
        return;
      }
      if (!silent || _historyOrders.isEmpty) {
        _historyOrdersError = e.message;
        shouldNotify = true;
      }
    } catch (_) {
      if (requestSeq != _historyOrdersRequestSeq || _isDisposed) {
        return;
      }
      if (!silent || _historyOrders.isEmpty) {
        _historyOrdersError = 'Gagal memuat riwayat pesanan.';
        shouldNotify = true;
      }
    } finally {
      if (requestSeq == _historyOrdersRequestSeq && !_isDisposed) {
        _isFetchingHistoryOrders = false;
        _isLoadingHistoryOrders = false;
        if (shouldNotify) {
          _safeNotify();
        }
      }
    }
  }

  /// Fetches the latest status and snapshot details for [orderId] (`GET /orders/{id}`).
  Future<OrderModel?> fetchOrderDetail(int orderId) async {
    if (_isDisposed) {
      return null;
    }

    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      return null;
    }

    final requestSeq = (_detailRequestSeq[orderId] ?? 0) + 1;
    _detailRequestSeq[orderId] = requestSeq;

    try {
      final response = await _repository.getOrderDetail(
        token: token,
        orderId: orderId,
      );
      if (_isDisposed) {
        return null;
      }
      if (_detailRequestSeq[orderId] != requestSeq) {
        return findOrderById(orderId);
      }
      _onServerTimeUpdated?.call(response.rawServerTime);
      upsertOrder(response.data);
      return findOrderById(orderId) ?? response.data;
    } on ApiException catch (e) {
      if (_isDisposed) {
        return null;
      }
      if (_detailRequestSeq[orderId] != requestSeq) {
        return findOrderById(orderId);
      }
      if (e.statusCode == 401) {
        await _onUnauthorized(e.message);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Cancels a `MENUNGGU` order (`POST /orders/{id}/cancel`) and handles `BR-01`
  /// race-condition conflicts by immediately refreshing the latest order status.
  Future<CancelOrderResult> cancelOrder({
    required int orderId,
    required String cancelReason,
    String? mockScenarioOverride,
  }) async {
    if (_isDisposed || _cancellingOrderId == orderId) {
      return const CancelOrderResult(
        isSuccess: false,
        isConflict: false,
        message: 'Permintaan pembatalan sedang diproses.',
      );
    }

    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      await _onUnauthorized();
      return const CancelOrderResult(
        isSuccess: false,
        isConflict: false,
        message: 'Sesi berakhir. Silakan login kembali.',
      );
    }

    _cancellingOrderId = orderId;
    _safeNotify();

    try {
      final response = await _repository.cancelOrder(
        token: token,
        orderId: orderId,
        cancelReason: cancelReason,
        mockScenarioOverride: mockScenarioOverride,
      );
      if (_isDisposed) {
        return const CancelOrderResult(
          isSuccess: false,
          isConflict: false,
          message: 'Operasi dibatalkan.',
        );
      }

      _detailRequestSeq[orderId] = (_detailRequestSeq[orderId] ?? 0) + 1;
      _onServerTimeUpdated?.call(response.rawServerTime);
      final updated = response.data;
      upsertOrder(updated);
      return CancelOrderResult(
        isSuccess: true,
        isConflict: false,
        message: response.message.isNotEmpty
            ? response.message
            : 'Pesanan berhasil dibatalkan.',
        order: updated,
      );
    } on ApiException catch (e) {
      if (_isDisposed) {
        return const CancelOrderResult(
          isSuccess: false,
          isConflict: false,
          message: 'Operasi dibatalkan.',
        );
      }
      if (e.statusCode == 401) {
        await _onUnauthorized(e.message);
        return CancelOrderResult(
          isSuccess: false,
          isConflict: false,
          message: e.message,
        );
      }

      final normalizedCode = e.code.trim().toUpperCase();
      final isConflict = normalizedCode == 'ORDER_CANNOT_BE_CANCELLED' ||
          normalizedCode == 'ORDER_STATUS_CONFLICT' ||
          e.statusCode == 409;

      if (isConflict) {
        final refreshed = await fetchOrderDetail(orderId);
        final detailsMap = e.details is Map<String, dynamic>
            ? e.details as Map<String, dynamic>
            : null;
        final currentStatusRaw = detailsMap?['current_status'] as String?;
        final currentStatus = refreshed?.status ??
            (currentStatusRaw != null
                ? OrderStatus.fromApi(currentStatusRaw)
                : OrderStatus.unknown);

        final friendlyMessage = currentStatus == OrderStatus.diproses
            ? 'Pesanan sudah mulai diproses oleh barista dan tidak dapat dibatalkan.'
            : e.message;

        return CancelOrderResult(
          isSuccess: false,
          isConflict: true,
          message: friendlyMessage,
          order: refreshed,
        );
      }

      return CancelOrderResult(
        isSuccess: false,
        isConflict: false,
        message: e.message,
      );
    } catch (_) {
      return const CancelOrderResult(
        isSuccess: false,
        isConflict: false,
        message: 'Gagal membatalkan pesanan. Silakan coba lagi.',
      );
    } finally {
      if (!_isDisposed && _cancellingOrderId == orderId) {
        _cancellingOrderId = null;
        _safeNotify();
      }
    }
  }

  void upsertOrder(OrderModel order) {
    final existing = findOrderById(order.id);
    if (existing != null) {
      if (_wouldRegressStatus(existing, order)) {
        return;
      }
      if (existing == order) {
        return;
      }
    }

    _upsertOrderInList(_sessionOrders, order);
    if (_latestOrder == null || _latestOrder!.id == order.id) {
      _latestOrder = order;
    }

    _activeOrders.removeWhere((existing) => existing.id == order.id);
    _historyOrders.removeWhere((existing) => existing.id == order.id);

    if (order.status.isActive) {
      _activeOrders.insert(0, order);
      _activeOrders.sort(_compareOrdersNewestFirst);
    } else if (order.status.isTerminal) {
      _historyOrders.insert(0, order);
      _historyOrders.sort(_compareOrdersNewestFirst);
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
          cartController.markOutletClosed();
        }
      } else if (checkoutError.kind == CheckoutFailureKind.menuUnavailable) {
        if (checkoutError.unavailableMenuIds.isNotEmpty) {
          cartController.markMenusUnavailable(checkoutError.unavailableMenuIds);
        } else {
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
    _historyOrdersRequestSeq++;
    _detailRequestSeq.clear();
    _isSubmitting = false;
    _isLoadingActiveOrders = false;
    _isFetchingActiveOrders = false;
    _hasLoadedActiveOrders = false;
    _activeOrdersError = null;
    _isLoadingHistoryOrders = false;
    _isFetchingHistoryOrders = false;
    _hasLoadedHistoryOrders = false;
    _historyOrdersError = null;
    _cancellingOrderId = null;
    _lastCheckoutError = null;
    _latestOrder = null;
    _activeOrders.clear();
    _historyOrders.clear();
    _sessionOrders.clear();
    _safeNotify();
  }

  static int _statusRank(OrderStatus status) {
    switch (status) {
      case OrderStatus.menunggu:
        return 0;
      case OrderStatus.diproses:
        return 1;
      case OrderStatus.siapDiambil:
        return 2;
      case OrderStatus.selesai:
      case OrderStatus.dibatalkan:
        return 3;
      case OrderStatus.unknown:
        return -1;
    }
  }

  static bool _wouldRegressStatus(OrderModel existing, OrderModel incoming) {
    final existingRank = _statusRank(existing.status);
    final incomingRank = _statusRank(incoming.status);
    if (incomingRank < existingRank) {
      return true;
    }
    if (existing.status.isTerminal && incoming.status != existing.status) {
      return true;
    }
    return false;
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
