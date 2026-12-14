import '../data/catalog_models.dart';

/// What the customer has picked for one product: options and quantity.
///
/// The prices here are indicative. The official price is calculated by the
/// server when the quote is requested.
class ProductSelection {
  const ProductSelection({
    required this.product,
    this.picks = const {},
    this.quantity = 1,
    this.note = '',
  });

  static const int maxQuantity = 50;

  final Product product;

  /// Chosen option ids per option group id.
  final Map<int, Set<int>> picks;
  final int quantity;
  final String note;

  Set<int> picked(OptionGroup group) => picks[group.id] ?? const {};

  /// Toggles an option, respecting the group's maximum. For single-choice
  /// groups the new option replaces the old one.
  ProductSelection toggle(OptionGroup group, ProductOption option) {
    if (!option.isAvailable) return this;

    final current = {...picked(group)};

    if (current.contains(option.id)) {
      // A single-choice group that is required keeps its choice.
      if (!(group.isSingleChoice && group.isRequired)) current.remove(option.id);
    } else if (group.isSingleChoice) {
      current
        ..clear()
        ..add(option.id);
    } else if (current.length < group.maxSelect) {
      current.add(option.id);
    }

    return _copy(picks: {...picks, group.id: current});
  }

  ProductSelection withQuantity(int value) =>
      _copy(quantity: value.clamp(1, maxQuantity));

  ProductSelection withNote(String value) => _copy(note: value);

  /// Groups still short of their minimum.
  List<OptionGroup> get missingGroups => [
    for (final group in product.optionGroups)
      if (picked(group).length < group.minSelect) group,
  ];

  bool get isValid => product.isAvailable && missingGroups.isEmpty;

  int get unitPriceMinor {
    var total = product.priceMinor;
    for (final group in product.optionGroups) {
      for (final option in group.options) {
        if (picked(group).contains(option.id)) total += option.priceDeltaMinor;
      }
    }
    return total;
  }

  int get totalMinor => unitPriceMinor * quantity;

  ProductSelection _copy({
    Map<int, Set<int>>? picks,
    int? quantity,
    String? note,
  }) => ProductSelection(
    product: product,
    picks: picks ?? this.picks,
    quantity: quantity ?? this.quantity,
    note: note ?? this.note,
  );
}
