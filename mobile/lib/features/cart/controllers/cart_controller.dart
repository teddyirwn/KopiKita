import 'package:flutter/foundation.dart';

import '../../catalog/models/menu_model.dart';
import '../../catalog/models/outlet_model.dart';
import '../models/cart_item_model.dart';

/// Result of attempting to add or increment a menu item in [CartController].
enum CartAddStatus {
  added,
  reachedMaxLimit,
  alreadyAtMaxLimit,
  outletMismatch,
  menuUnavailable,
}

/// ViewModel managing the customer's single-outlet shopping cart, per-menu
/// portion cap (`BR-03`), optional `customer_note`, and outlet status sync (`BR-07`).
class CartController extends ChangeNotifier {
  static const int maxQuantityPerMenu = CartItemModel.maxQuantityPerMenu;
  static const int maxCustomerNoteLength = 200;
  static const String maxQuantityFeedbackMessage = 'Maksimal 5 porsi per menu';

  OutletModel? _outlet;
  final List<CartItemModel> _items = <CartItemModel>[];
  String _customerNote = '';
  bool _isDisposed = false;

  OutletModel? get outlet => _outlet;
  List<CartItemModel> get items => List<CartItemModel>.unmodifiable(_items);
  bool get isEmpty => _items.isEmpty;
  bool get isNotEmpty => _items.isNotEmpty;
  int get totalItemCount =>
      _items.fold<int>(0, (sum, item) => sum + item.quantity);
  int get uniqueMenuCount => _items.length;
  int get totalAmount =>
      _items.fold<int>(0, (sum, item) => sum + item.subtotal);
  String get customerNote => _customerNote;

  String? get normalizedCustomerNote {
    final trimmed = _customerNote.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  bool get isOutletOpen => _outlet?.isOpenNow ?? true;

  bool get hasUnavailableItems =>
      _items.any((item) => !item.menu.isAvailable);

  List<CartItemModel> get unavailableItems =>
      List<CartItemModel>.unmodifiable(
        _items.where((item) => !item.menu.isAvailable),
      );

  bool get canCheckout => isNotEmpty && isOutletOpen && !hasUnavailableItems;

  bool requiresOutletSwitch(int targetOutletId) {
    return _items.isNotEmpty && _outlet != null && _outlet!.id != targetOutletId;
  }

  int quantityForMenu(int menuId, {int? outletId}) {
    if (outletId != null && _outlet?.id != outletId) {
      return 0;
    }
    for (final item in _items) {
      if (item.menu.id == menuId) {
        return item.quantity;
      }
    }
    return 0;
  }

  bool isMenuAtMaxQuantity(int menuId, {int? outletId}) {
    return quantityForMenu(menuId, outletId: outletId) >= maxQuantityPerMenu;
  }

  CartAddStatus addItem({
    required OutletModel outlet,
    required MenuModel menu,
  }) {
    if (!menu.isAvailable) {
      return CartAddStatus.menuUnavailable;
    }
    if (requiresOutletSwitch(outlet.id)) {
      return CartAddStatus.outletMismatch;
    }

    _outlet = _outlet == null ? outlet : _outlet!.mergeWith(outlet);

    final index = _items.indexWhere((item) => item.menu.id == menu.id);
    if (index == -1) {
      _items.add(CartItemModel(menu: menu, quantity: 1));
      _safeNotify();
      return CartAddStatus.added;
    }

    final existing = _items[index];
    if (existing.quantity >= maxQuantityPerMenu) {
      return CartAddStatus.alreadyAtMaxLimit;
    }

    final nextQuantity = existing.quantity + 1;
    _items[index] = existing.copyWith(menu: menu, quantity: nextQuantity);
    _safeNotify();
    return nextQuantity >= maxQuantityPerMenu
        ? CartAddStatus.reachedMaxLimit
        : CartAddStatus.added;
  }

  CartAddStatus replaceOutletAndAdd({
    required OutletModel outlet,
    required MenuModel menu,
  }) {
    if (!menu.isAvailable) {
      return CartAddStatus.menuUnavailable;
    }

    _items.clear();
    _customerNote = '';
    _outlet = outlet;
    _items.add(CartItemModel(menu: menu, quantity: 1));
    _safeNotify();
    return CartAddStatus.added;
  }

  CartAddStatus incrementItem(int menuId) {
    final index = _items.indexWhere((item) => item.menu.id == menuId);
    if (index == -1) {
      return CartAddStatus.menuUnavailable;
    }

    final existing = _items[index];
    if (!existing.menu.isAvailable) {
      return CartAddStatus.menuUnavailable;
    }
    if (existing.quantity >= maxQuantityPerMenu) {
      return CartAddStatus.alreadyAtMaxLimit;
    }

    final nextQuantity = existing.quantity + 1;
    _items[index] = existing.copyWith(quantity: nextQuantity);
    _safeNotify();
    return nextQuantity >= maxQuantityPerMenu
        ? CartAddStatus.reachedMaxLimit
        : CartAddStatus.added;
  }

  void decrementItem(int menuId) {
    final index = _items.indexWhere((item) => item.menu.id == menuId);
    if (index == -1) {
      return;
    }

    final existing = _items[index];
    if (existing.quantity <= 1) {
      _items.removeAt(index);
    } else {
      _items[index] = existing.copyWith(quantity: existing.quantity - 1);
    }

    if (_items.isEmpty) {
      _outlet = null;
      _customerNote = '';
    }
    _safeNotify();
  }

  void removeItem(int menuId) {
    final previousLength = _items.length;
    _items.removeWhere((item) => item.menu.id == menuId);
    if (_items.length == previousLength) {
      return;
    }

    if (_items.isEmpty) {
      _outlet = null;
      _customerNote = '';
    }
    _safeNotify();
  }

  void removeUnavailableItems() {
    final previousLength = _items.length;
    _items.removeWhere((item) => !item.menu.isAvailable);
    if (_items.length == previousLength) {
      return;
    }

    if (_items.isEmpty) {
      _outlet = null;
      _customerNote = '';
    }
    _safeNotify();
  }

  void setCustomerNote(String value) {
    final runes = value.runes;
    final clamped = runes.length > maxCustomerNoteLength
        ? String.fromCharCodes(runes.take(maxCustomerNoteLength))
        : value;
    if (clamped == _customerNote) {
      return;
    }
    _customerNote = clamped;
    _safeNotify();
  }

  /// Marks specific menu IDs in the cart as unavailable (`BR-04`) without
  /// removing valid items or discarding the user's cart.
  void markMenusUnavailable(Iterable<int> menuIds) {
    final targetIds = menuIds.toSet();
    if (targetIds.isEmpty || _items.isEmpty) {
      return;
    }

    var changed = false;
    for (var i = 0; i < _items.length; i++) {
      final item = _items[i];
      if (targetIds.contains(item.menu.id) && item.menu.isAvailable) {
        _items[i] = item.copyWith(
          menu: item.menu.copyWith(isAvailable: false),
        );
        changed = true;
      }
    }

    if (changed) {
      _safeNotify();
    }
  }

  /// Marks the cart's active outlet as closed (`BR-07`) when checkout is
  /// rejected with `OUTLET_CLOSED`.
  void markOutletClosed() {
    if (_outlet == null || !_outlet!.isOpenNow) {
      return;
    }
    _outlet = _outlet!.copyWith(isOpenNow: false);
    _safeNotify();
  }

  void clear() {
    if (_items.isEmpty && _outlet == null && _customerNote.isEmpty) {
      return;
    }
    _items.clear();
    _outlet = null;
    _customerNote = '';
    _safeNotify();
  }

  void syncOutlet(OutletModel freshOutlet) {
    if (_outlet == null || _outlet!.id != freshOutlet.id) {
      return;
    }
    final merged = _outlet!.mergeWith(freshOutlet);
    if (merged != _outlet) {
      _outlet = merged;
      _safeNotify();
    }
  }

  void syncOutlets(List<OutletModel> freshOutlets) {
    if (_outlet == null) {
      return;
    }
    for (final candidate in freshOutlets) {
      if (candidate.id == _outlet!.id) {
        syncOutlet(candidate);
        break;
      }
    }
  }

  void syncMenusForOutlet({
    required int outletId,
    required List<MenuModel> menus,
    bool markMissingAsUnavailable = false,
  }) {
    if (_outlet == null ||
        _outlet!.id != outletId ||
        _items.isEmpty ||
        (!markMissingAsUnavailable && menus.isEmpty)) {
      return;
    }

    final menuMap = <int, MenuModel>{
      for (final menu in menus) menu.id: menu,
    };

    var changed = false;
    for (var i = 0; i < _items.length; i++) {
      final item = _items[i];
      final freshMenu = menuMap[item.menu.id];
      if (freshMenu != null && freshMenu != item.menu) {
        _items[i] = item.copyWith(menu: freshMenu);
        changed = true;
      } else if (freshMenu == null &&
          markMissingAsUnavailable &&
          item.menu.isAvailable) {
        _items[i] = item.copyWith(
          menu: item.menu.copyWith(isAvailable: false),
        );
        changed = true;
      }
    }

    if (changed) {
      _safeNotify();
    }
  }

  /// Builds the `POST /api/v1/orders` payload matching `docs/openapi.yaml`.
  Map<String, dynamic> toOrderRequestPayload() {
    if (_outlet == null || _items.isEmpty) {
      throw StateError(
        'Keranjang kosong tidak dapat dibuat menjadi pesanan.',
      );
    }
    final note = normalizedCustomerNote;
    return <String, dynamic>{
      'outlet_id': _outlet!.id,
      'customer_note': ?note,
      'items': _items
          .map((item) => item.toOrderItemJson())
          .toList(growable: false),
    };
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
