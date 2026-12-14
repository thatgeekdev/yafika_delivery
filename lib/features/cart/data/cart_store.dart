import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/cart.dart';

/// Where the cart survives between launches. The cart holds no secrets.
abstract interface class CartStore {
  Future<Cart> load();

  Future<void> save(Cart cart);
}

class SharedPrefsCartStore implements CartStore {
  static const String _key = 'yafika.cart.v1';

  @override
  Future<Cart> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return const Cart();

    try {
      final json = jsonDecode(raw);
      return json is Map
          ? Cart.fromJson(json.map((k, v) => MapEntry(k.toString(), v)))
          : const Cart();
    } on Object {
      // A damaged cart must never block the app.
      return const Cart();
    }
  }

  @override
  Future<void> save(Cart cart) async {
    final prefs = await SharedPreferences.getInstance();
    if (cart.isEmpty) {
      await prefs.remove(_key);
    } else {
      await prefs.setString(_key, jsonEncode(cart.toJson()));
    }
  }
}

class InMemoryCartStore implements CartStore {
  InMemoryCartStore([this.saved = const Cart()]);

  Cart saved;

  @override
  Future<Cart> load() async => saved;

  @override
  Future<void> save(Cart cart) async => saved = cart;
}

final cartStoreProvider = Provider<CartStore>((ref) => SharedPrefsCartStore());
