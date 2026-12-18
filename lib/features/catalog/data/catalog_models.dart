int _int(Object? value) => (value as num).toInt();

List<T> _list<T>(Object? value, T Function(Map<String, Object?>) build) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is Map) build(item.map((k, v) => MapEntry(k.toString(), v))),
  ];
}

class Store {
  const Store({
    required this.id,
    required this.name,
    required this.isOpen,
    required this.isPaused,
    required this.acceptingOrders,
    this.description,
    this.addressLine,
    this.phone,
    this.logoUrl,
    this.categories = const [],
    this.ratingAverage,
    this.ratingCount = 0,
  });

  final int id;
  final String name;
  final String? description;
  final String? addressLine;
  final String? phone;
  final String? logoUrl;
  final bool isOpen;
  final bool isPaused;
  final bool acceptingOrders;
  final List<String> categories;

  /// One decimal, null while nobody has rated the store.
  final double? ratingAverage;
  final int ratingCount;

  factory Store.fromJson(Map<String, Object?> json) {
    final categories = json['categories'];

    return Store(
      id: _int(json['id']),
      name: json['name'].toString(),
      description: json['description'] as String?,
      addressLine: json['address_line'] as String?,
      phone: json['phone'] as String?,
      logoUrl: json['logo_url'] as String?,
      isOpen: json['is_open'] == true,
      isPaused: json['is_paused'] == true,
      acceptingOrders: json['accepting_orders'] == true,
      ratingAverage: (json['rating_average'] as num?)?.toDouble(),
      ratingCount: (json['rating_count'] as num?)?.toInt() ?? 0,
      categories: categories is List
          ? [
              for (final c in categories)
                if (c is Map) c['name'].toString(),
            ]
          : const [],
    );
  }
}

class StorePage {
  const StorePage({
    required this.stores,
    required this.page,
    required this.perPage,
    required this.total,
  });

  final List<Store> stores;
  final int page;
  final int perPage;
  final int total;

  bool get hasMore => page * perPage < total;
}

class ProductOption {
  const ProductOption({
    required this.id,
    required this.name,
    required this.priceDeltaMinor,
    required this.isAvailable,
  });

  final int id;
  final String name;
  final int priceDeltaMinor;
  final bool isAvailable;

  factory ProductOption.fromJson(Map<String, Object?> json) => ProductOption(
    id: _int(json['id']),
    name: json['name'].toString(),
    priceDeltaMinor: _int(json['price_delta_minor'] ?? 0),
    isAvailable: json['is_available'] != false,
  );
}

class OptionGroup {
  const OptionGroup({
    required this.id,
    required this.name,
    required this.minSelect,
    required this.maxSelect,
    required this.options,
  });

  final int id;
  final String name;
  final int minSelect;
  final int maxSelect;
  final List<ProductOption> options;

  bool get isRequired => minSelect > 0;

  /// Pick exactly one (radio) rather than several (checkboxes).
  bool get isSingleChoice => maxSelect == 1;

  factory OptionGroup.fromJson(Map<String, Object?> json) => OptionGroup(
    id: _int(json['id']),
    name: json['name'].toString(),
    minSelect: _int(json['min_select'] ?? 0),
    maxSelect: _int(json['max_select'] ?? 1),
    options: _list(json['options'], ProductOption.fromJson),
  );
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.priceMinor,
    required this.currency,
    required this.isAvailable,
    this.description,
    this.imageUrl,
    this.optionGroups = const [],
  });

  final int id;
  final String name;
  final String? description;
  final int priceMinor;
  final String currency;
  final String? imageUrl;
  final bool isAvailable;
  final List<OptionGroup> optionGroups;

  factory Product.fromJson(Map<String, Object?> json) => Product(
    id: _int(json['id']),
    name: json['name'].toString(),
    description: json['description'] as String?,
    priceMinor: _int(json['price_minor']),
    currency: json['currency']?.toString() ?? 'MZN',
    imageUrl: json['image_url'] as String?,
    isAvailable: json['is_available'] != false,
    optionGroups: _list(json['option_groups'], OptionGroup.fromJson),
  );
}

/// A menu section. Products without a section come first, with a null name.
class MenuSection {
  const MenuSection({required this.id, required this.name, required this.products});

  final int? id;
  final String? name;
  final List<Product> products;

  factory MenuSection.fromJson(Map<String, Object?> json) => MenuSection(
    id: json['id'] == null ? null : _int(json['id']),
    name: json['name'] as String?,
    products: _list(json['products'], Product.fromJson),
  );
}

class Menu {
  const Menu({required this.storeId, required this.sections});

  final int storeId;
  final List<MenuSection> sections;

  factory Menu.fromJson(Map<String, Object?> json) => Menu(
    storeId: _int(json['store_id']),
    sections: _list(json['sections'], MenuSection.fromJson),
  );
}
