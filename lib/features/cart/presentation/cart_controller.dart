import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../catalog/data/catalog_models.dart';
import '../../catalog/domain/product_selection.dart';
import '../data/cart_store.dart';
import '../domain/cart.dart';

/// The cart plus whether the saved one has been read yet.
class CartState {
  const CartState({this.cart = const Cart(), this.loaded = false});

  final Cart cart;
  final bool loaded;
}

enum AddResult { added, differentStore, full }

class CartController extends Notifier<CartState> {
  @override
  CartState build() {
    Future.microtask(_load);
    return const CartState();
  }

  CartStore get _store => ref.read(cartStoreProvider);

  Future<void> _load() async {
    final saved = await _store.load();
    state = CartState(cart: saved, loaded: true);
  }

  /// Adds the product. If the cart holds another store's items, nothing
  /// changes and [AddResult.differentStore] asks the screen to confirm.
  AddResult add(Store store, ProductSelection selection) {
    final current = state.cart;

    if (!current.isEmpty && !current.belongsTo(store.id)) {
      return AddResult.differentStore;
    }

    final next = current.add(
      store: store.id,
      name: store.name,
      line: CartLine.fromSelection(selection),
    );

    if (identical(next, current)) return AddResult.full;

    _set(next);
    return AddResult.added;
  }

  /// Empties the cart and starts a new one with this product.
  void replaceWith(Store store, ProductSelection selection) {
    _set(
      const Cart().add(
        store: store.id,
        name: store.name,
        line: CartLine.fromSelection(selection),
      ),
    );
  }

  void setQuantity(String key, int quantity) =>
      _set(state.cart.setQuantity(key, quantity));

  void remove(String key) => _set(state.cart.remove(key));

  void clear() => _set(const Cart());

  void _set(Cart cart) {
    state = CartState(cart: cart, loaded: true);
    _store.save(cart);
  }
}

final cartProvider = NotifierProvider<CartController, CartState>(
  CartController.new,
);
