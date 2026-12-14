import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/network_providers.dart';
import '../../cart/domain/cart.dart';
import 'order_models.dart';

class OrderRepository {
  OrderRepository(this._api);

  final ApiClient _api;

  /// Asks the server to price the cart. The app sends no prices.
  Future<Quote> quote({
    required int storeId,
    required int addressId,
    required List<CartLine> lines,
  }) async {
    final response = await _api.post(
      '/quotes',
      data: {
        'store_id': storeId,
        'address_id': addressId,
        'items': [
          for (final line in lines)
            {
              'product_id': line.productId,
              'quantity': line.quantity,
              'option_ids': line.optionIds,
            },
        ],
      },
    );

    return Quote.fromJson(response.dataAsMap);
  }

  /// Places the order. The same [idempotencyKey] never creates two orders.
  Future<Order> place({
    required String quoteId,
    required String idempotencyKey,
    String paymentMethod = 'cash',
    String? notes,
  }) async {
    final response = await _api.post(
      '/orders',
      data: {
        'quote_id': quoteId,
        'payment_method': paymentMethod,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
      options: Options(headers: {'Idempotency-Key': idempotencyKey}),
    );

    return Order.fromJson(response.dataAsMap);
  }

  Future<List<Order>> list({bool? active}) async {
    final response = await _api.get(
      '/orders',
      query: {if (active != null) 'active': active ? 1 : 0, 'per_page': 50},
    );
    final data = response.data;

    return [
      if (data is List)
        for (final o in data)
          if (o is Map) Order.fromJson(o.map((k, v) => MapEntry(k.toString(), v))),
    ];
  }

  Future<Order> get(int id) async {
    final response = await _api.get('/orders/$id');
    return Order.fromJson(response.dataAsMap);
  }

  /// The delivery of an order, or null while the order has none yet.
  Future<OrderDelivery?> delivery(int id) async {
    try {
      final response = await _api.get('/orders/$id/delivery');
      return OrderDelivery.fromJson(response.dataAsMap);
    } on ApiException catch (e) {
      if (e.code == 'delivery_not_found') return null;
      rethrow;
    }
  }

  Future<Order> cancel(int id, String reason) async {
    final response = await _api.post('/orders/$id/cancel', data: {'reason': reason});
    return Order.fromJson(response.dataAsMap);
  }
}

final orderRepositoryProvider = Provider<OrderRepository>(
  (ref) => OrderRepository(ref.watch(apiClientProvider)),
);
