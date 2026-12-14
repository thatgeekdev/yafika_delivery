import '../../catalog/domain/product_selection.dart';

/// One line of the cart. Prices are indicative; the server prices the order.
class CartLine {
  const CartLine({
    required this.productId,
    required this.name,
    required this.currency,
    required this.unitPriceMinor,
    required this.quantity,
    this.optionIds = const [],
    this.optionNames = const [],
    this.note = '',
  });

  final int productId;
  final String name;
  final String currency;
  final int unitPriceMinor;
  final int quantity;

  /// Sorted, so the same choices always compare equal.
  final List<int> optionIds;
  final List<String> optionNames;
  final String note;

  int get totalMinor => unitPriceMinor * quantity;

  /// Two lines with the same key are the same dish and are merged.
  String get key => '$productId|${optionIds.join(',')}|${note.trim()}';

  CartLine withQuantity(int value) => CartLine(
    productId: productId,
    name: name,
    currency: currency,
    unitPriceMinor: unitPriceMinor,
    quantity: value,
    optionIds: optionIds,
    optionNames: optionNames,
    note: note,
  );

  factory CartLine.fromSelection(ProductSelection selection) {
    final ids = <int>[];
    final names = <String>[];

    for (final group in selection.product.optionGroups) {
      for (final option in group.options) {
        if (selection.picked(group).contains(option.id)) {
          ids.add(option.id);
          names.add(option.name);
        }
      }
    }

    // Keep ids and names in the same (id) order.
    final order = List.generate(ids.length, (i) => i)
      ..sort((a, b) => ids[a].compareTo(ids[b]));

    return CartLine(
      productId: selection.product.id,
      name: selection.product.name,
      currency: selection.product.currency,
      unitPriceMinor: selection.unitPriceMinor,
      quantity: selection.quantity,
      optionIds: [for (final i in order) ids[i]],
      optionNames: [for (final i in order) names[i]],
      note: selection.note.trim(),
    );
  }

  Map<String, Object?> toJson() => {
    'product_id': productId,
    'name': name,
    'currency': currency,
    'unit_price_minor': unitPriceMinor,
    'quantity': quantity,
    'option_ids': optionIds,
    'option_names': optionNames,
    'note': note,
  };

  factory CartLine.fromJson(Map<String, Object?> json) => CartLine(
    productId: (json['product_id'] as num).toInt(),
    name: json['name'].toString(),
    currency: json['currency']?.toString() ?? 'MZN',
    unitPriceMinor: (json['unit_price_minor'] as num).toInt(),
    quantity: (json['quantity'] as num).toInt(),
    optionIds: [
      for (final v in (json['option_ids'] as List? ?? const [])) (v as num).toInt(),
    ],
    optionNames: [
      for (final v in (json['option_names'] as List? ?? const [])) v.toString(),
    ],
    note: json['note']?.toString() ?? '',
  );
}

/// A cart holds lines from one store only.
class Cart {
  const Cart({this.storeId, this.storeName, this.lines = const []});

  static const int maxLines = 30;
  static const int maxQuantity = 50;

  final int? storeId;
  final String? storeName;
  final List<CartLine> lines;

  bool get isEmpty => lines.isEmpty;

  int get itemCount => lines.fold(0, (sum, l) => sum + l.quantity);

  int get subtotalMinor => lines.fold(0, (sum, l) => sum + l.totalMinor);

  String get currency => lines.isEmpty ? 'MZN' : lines.first.currency;

  bool belongsTo(int store) => storeId == store;

  /// Adds a line, merging with an identical one. Returns the same cart when the
  /// limits would be exceeded. The caller must have emptied the cart first if
  /// the store changed.
  Cart add({required int store, required String name, required CartLine line}) {
    final merged = [...lines];
    final index = merged.indexWhere((l) => l.key == line.key);

    if (index >= 0) {
      final quantity = (merged[index].quantity + line.quantity).clamp(1, maxQuantity);
      merged[index] = merged[index].withQuantity(quantity);
    } else {
      if (merged.length >= maxLines) return this;
      merged.add(line.withQuantity(line.quantity.clamp(1, maxQuantity)));
    }

    return Cart(storeId: store, storeName: name, lines: merged);
  }

  Cart setQuantity(String key, int quantity) {
    if (quantity <= 0) return remove(key);

    return Cart(
      storeId: storeId,
      storeName: storeName,
      lines: [
        for (final l in lines)
          l.key == key ? l.withQuantity(quantity.clamp(1, maxQuantity)) : l,
      ],
    );
  }

  Cart remove(String key) {
    final rest = [for (final l in lines) if (l.key != key) l];

    return rest.isEmpty ? const Cart() : Cart(storeId: storeId, storeName: storeName, lines: rest);
  }

  Map<String, Object?> toJson() => {
    'store_id': storeId,
    'store_name': storeName,
    'lines': [for (final l in lines) l.toJson()],
  };

  factory Cart.fromJson(Map<String, Object?> json) {
    final lines = json['lines'];

    final parsed = [
      if (lines is List)
        for (final l in lines)
          if (l is Map) CartLine.fromJson(l.map((k, v) => MapEntry(k.toString(), v))),
    ];

    if (parsed.isEmpty || json['store_id'] == null) return const Cart();

    return Cart(
      storeId: (json['store_id'] as num).toInt(),
      storeName: json['store_name']?.toString(),
      lines: parsed,
    );
  }
}
