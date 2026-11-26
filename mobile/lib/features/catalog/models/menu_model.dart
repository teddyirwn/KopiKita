import '../../../core/network/api_exception.dart';
import 'category_model.dart';
import 'outlet_model.dart';

/// Menu item entity scoped to an outlet's availability (`BR-04`).
class MenuModel {
  const MenuModel({
    required this.id,
    required this.code,
    required this.name,
    required this.description,
    required this.basePrice,
    required this.imageUrl,
    required this.isAvailable,
    required this.category,
  });

  factory MenuModel.fromJson(Map<String, dynamic> json) {
    final rawImage = (json['image_url'] as String?)?.trim();
    final categoryJson = json['category'];
    final CategoryModel category;
    if (categoryJson is Map<String, dynamic>) {
      category = CategoryModel.fromJson(categoryJson);
    } else {
      category = CategoryModel(
        id: (json['category_id'] as num?)?.toInt() ?? 0,
        slug: '',
        name: 'Menu',
      );
    }

    return MenuModel(
      id: (json['id'] as num).toInt(),
      code: (json['code'] as String? ?? '').trim(),
      name: (json['name'] as String? ?? '').trim(),
      description: (json['description'] as String? ?? '').trim(),
      basePrice: (json['base_price'] as num?)?.toInt() ?? 0,
      imageUrl: (rawImage == null || rawImage.isEmpty) ? null : rawImage,
      isAvailable: json['is_available'] as bool? ?? true,
      category: category,
    );
  }

  final int id;
  final String code;
  final String name;
  final String description;
  final int basePrice;
  final String? imageUrl;
  final bool isAvailable;
  final CategoryModel category;

  MenuModel copyWith({
    int? id,
    String? code,
    String? name,
    String? description,
    int? basePrice,
    String? imageUrl,
    bool clearImageUrl = false,
    bool? isAvailable,
    CategoryModel? category,
  }) {
    return MenuModel(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      description: description ?? this.description,
      basePrice: basePrice ?? this.basePrice,
      imageUrl: clearImageUrl ? null : (imageUrl ?? this.imageUrl),
      isAvailable: isAvailable ?? this.isAvailable,
      category: category ?? this.category,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is MenuModel &&
            other.id == id &&
            other.code == code &&
            other.name == name &&
            other.description == description &&
            other.basePrice == basePrice &&
            other.imageUrl == imageUrl &&
            other.isAvailable == isAvailable &&
            other.category == category);
  }

  @override
  int get hashCode => Object.hash(
        id,
        code,
        name,
        description,
        basePrice,
        imageUrl,
        isAvailable,
        category,
      );
}

/// Response payload for `GET /api/v1/outlets/{outletId}/menus`.
class OutletMenuCatalog {
  const OutletMenuCatalog({
    required this.outlet,
    required this.menus,
  });

  factory OutletMenuCatalog.fromJson(Map<String, dynamic> json) {
    final outletJson = json['outlet'];
    final menusJson = json['menus'];
    if (outletJson is! Map<String, dynamic> || menusJson is! List<dynamic>) {
      throw const ApiException(
        statusCode: 500,
        code: 'INVALID_RESPONSE',
        message: 'Data katalog menu outlet tidak valid pada respons server.',
      );
    }

    final parsedMenus = menusJson
        .whereType<Map<String, dynamic>>()
        .map(MenuModel.fromJson)
        .toList(growable: false);

    return OutletMenuCatalog(
      outlet: OutletModel.fromJson(outletJson),
      menus: parsedMenus,
    );
  }

  final OutletModel outlet;
  final List<MenuModel> menus;
}
