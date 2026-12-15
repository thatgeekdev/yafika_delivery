import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/features/catalog/data/catalog_models.dart';
import 'package:yafika_delivery/features/catalog/domain/product_selection.dart';

const size = OptionGroup(
  id: 1,
  name: 'Tamanho',
  minSelect: 1,
  maxSelect: 1,
  options: [
    ProductOption(id: 10, name: 'Normal', priceDeltaMinor: 0, isAvailable: true),
    ProductOption(id: 11, name: 'Grande', priceDeltaMinor: 5000, isAvailable: true),
    ProductOption(id: 12, name: 'Gigante', priceDeltaMinor: 9000, isAvailable: false),
  ],
);

const extras = OptionGroup(
  id: 2,
  name: 'Extras',
  minSelect: 0,
  maxSelect: 2,
  options: [
    ProductOption(id: 20, name: 'Queijo', priceDeltaMinor: 1500, isAvailable: true),
    ProductOption(id: 21, name: 'Ovo', priceDeltaMinor: 1000, isAvailable: true),
    ProductOption(id: 22, name: 'Bacon', priceDeltaMinor: 2500, isAvailable: true),
  ],
);

const burger = Product(
  id: 1,
  name: 'Hambúrguer',
  priceMinor: 25000,
  currency: 'MZN',
  isAvailable: true,
  optionGroups: [size, extras],
);

void main() {
  test('a required group blocks the selection until it is chosen', () {
    const empty = ProductSelection(product: burger);

    expect(empty.isValid, false);
    expect(empty.missingGroups.map((g) => g.name), ['Tamanho']);

    final chosen = empty.toggle(size, size.options[0]);
    expect(chosen.isValid, true);
    expect(chosen.missingGroups, isEmpty);
  });

  test('choosing options updates the indicative price', () {
    var s = const ProductSelection(product: burger);
    s = s.toggle(size, size.options[1]); // Grande +50,00
    s = s.toggle(extras, extras.options[0]); // Queijo +15,00

    expect(s.unitPriceMinor, 25000 + 5000 + 1500);
    expect(s.withQuantity(3).totalMinor, 3 * 31500);
  });

  test('a single-choice group replaces the previous option', () {
    var s = const ProductSelection(product: burger);
    s = s.toggle(size, size.options[0]).toggle(size, size.options[1]);

    expect(s.picked(size), {11});
  });

  test('a required single-choice option cannot be unticked', () {
    var s = const ProductSelection(product: burger);
    s = s.toggle(size, size.options[0]).toggle(size, size.options[0]);

    expect(s.picked(size), {10});
  });

  test('a multi-choice group stops at its maximum and allows unticking', () {
    var s = const ProductSelection(product: burger);
    s = s
        .toggle(extras, extras.options[0])
        .toggle(extras, extras.options[1])
        .toggle(extras, extras.options[2]); // over the limit: ignored

    expect(s.picked(extras), {20, 21});

    s = s.toggle(extras, extras.options[0]);
    expect(s.picked(extras), {21});
  });

  test('unavailable options cannot be chosen', () {
    final s = const ProductSelection(product: burger).toggle(size, size.options[2]);

    expect(s.picked(size), isEmpty);
  });

  test('quantity stays between 1 and the maximum', () {
    const s = ProductSelection(product: burger);

    expect(s.withQuantity(0).quantity, 1);
    expect(s.withQuantity(999).quantity, ProductSelection.maxQuantity);
  });

  test('an unavailable product is never valid', () {
    const gone = Product(
      id: 2,
      name: 'Esgotado',
      priceMinor: 1000,
      currency: 'MZN',
      isAvailable: false,
    );

    expect(const ProductSelection(product: gone).isValid, false);
  });
}
