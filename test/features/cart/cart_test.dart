import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/features/cart/domain/cart.dart';
import 'package:yafika_delivery/features/catalog/domain/product_selection.dart';

import '../../support/catalog_fakes.dart';

CartLine line({int product = 100, int qty = 1, List<int> options = const [10], String note = ''}) =>
    CartLine(
      productId: product,
      name: 'Pizza',
      currency: 'MZN',
      unitPriceMinor: 35000,
      quantity: qty,
      optionIds: options,
      note: note,
    );

void main() {
  test('an empty cart has no store and no total', () {
    const cart = Cart();

    expect(cart.isEmpty, true);
    expect(cart.itemCount, 0);
    expect(cart.subtotalMinor, 0);
  });

  test('adding sets the store and totals the lines', () {
    final cart = const Cart()
        .add(store: 1, name: 'Pizzaria Beira', line: line(qty: 2))
        .add(store: 1, name: 'Pizzaria Beira', line: line(product: 7, qty: 1));

    expect(cart.storeId, 1);
    expect(cart.storeName, 'Pizzaria Beira');
    expect(cart.itemCount, 3);
    expect(cart.subtotalMinor, 3 * 35000);
  });

  test('the same product with the same choices is merged', () {
    final cart = const Cart()
        .add(store: 1, name: 'P', line: line(qty: 2))
        .add(store: 1, name: 'P', line: line(qty: 3));

    expect(cart.lines, hasLength(1));
    expect(cart.lines.single.quantity, 5);
  });

  test('different options or notes stay as separate lines', () {
    final cart = const Cart()
        .add(store: 1, name: 'P', line: line(options: [10]))
        .add(store: 1, name: 'P', line: line(options: [11]))
        .add(store: 1, name: 'P', line: line(options: [10], note: 'sem cebola'));

    expect(cart.lines, hasLength(3));
  });

  test('quantity is capped at 50 when merging', () {
    final cart = const Cart()
        .add(store: 1, name: 'P', line: line(qty: 40))
        .add(store: 1, name: 'P', line: line(qty: 40));

    expect(cart.lines.single.quantity, Cart.maxQuantity);
  });

  test('the cart refuses a 31st different line', () {
    var cart = const Cart();
    for (var i = 0; i < Cart.maxLines; i++) {
      cart = cart.add(store: 1, name: 'P', line: line(product: i + 1));
    }

    final over = cart.add(store: 1, name: 'P', line: line(product: 999));

    expect(identical(over, cart), true);
    expect(over.lines, hasLength(Cart.maxLines));
  });

  test('setting a quantity to zero removes the line; the last removal empties the cart', () {
    var cart = const Cart().add(store: 1, name: 'P', line: line());
    final key = cart.lines.single.key;

    cart = cart.setQuantity(key, 4);
    expect(cart.itemCount, 4);

    cart = cart.setQuantity(key, 0);
    expect(cart.isEmpty, true);
    expect(cart.storeId, isNull);
  });

  test('a line built from a selection keeps ids and names in id order', () {
    final selection = const ProductSelection(product: pizza)
        .toggle(sizeGroup, sizeGroup.options[1])
        .withQuantity(2);

    final built = CartLine.fromSelection(selection);

    expect(built.optionIds, [11]);
    expect(built.optionNames, ['Grande']);
    expect(built.unitPriceMinor, 45000);
    expect(built.totalMinor, 90000);
  });

  test('the cart survives a JSON round trip', () {
    final cart = const Cart().add(
      store: 3,
      name: 'Padaria',
      line: line(qty: 2, options: [10, 11], note: 'bem passada'),
    );

    final restored = Cart.fromJson(
      (jsonDecode(jsonEncode(cart.toJson())) as Map).cast<String, Object?>(),
    );

    expect(restored.storeId, 3);
    expect(restored.lines.single.optionIds, [10, 11]);
    expect(restored.lines.single.note, 'bem passada');
    expect(restored.subtotalMinor, cart.subtotalMinor);
  });

  test('a damaged saved cart becomes an empty one', () {
    expect(Cart.fromJson(const {'store_id': null, 'lines': []}).isEmpty, true);
    expect(Cart.fromJson(const {'store_id': 1, 'lines': 'lixo'}).isEmpty, true);
  });
}
