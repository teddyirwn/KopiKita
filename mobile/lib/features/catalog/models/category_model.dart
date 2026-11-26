/// Menu category entity matching `/api/v1/categories`.
class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.slug,
    required this.name,
    this.icon,
    this.sortOrder = 0,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    final rawIcon = (json['icon'] as String?)?.trim();
    return CategoryModel(
      id: (json['id'] as num).toInt(),
      slug: (json['slug'] as String? ?? '').trim(),
      name: (json['name'] as String? ?? '').trim(),
      icon: (rawIcon == null || rawIcon.isEmpty) ? null : rawIcon,
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
    );
  }

  final int id;
  final String slug;
  final String name;
  final String? icon;
  final int sortOrder;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CategoryModel &&
            other.id == id &&
            other.slug == slug &&
            other.name == name &&
            other.icon == icon &&
            other.sortOrder == sortOrder);
  }

  @override
  int get hashCode => Object.hash(id, slug, name, icon, sortOrder);
}
