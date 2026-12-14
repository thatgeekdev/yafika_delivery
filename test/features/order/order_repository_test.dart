import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/core/format/dates.dart';
import 'package:yafika_delivery/core/network/api_client.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/core/network/dio_factory.dart';
import 'package:yafika_delivery/features/cart/domain/cart.dart';
import 'package:yafika_delivery/features/order/data/order_models.dart';
import 'package:yafika_delivery/features/order/data/order_repository.dart';

import '../../support/fake_http_adapter.dart';

const quoteJson = {
  'id': '01JABCDEF',
  'store_id': 1,
  'address_id': 7,
  'currency': 'MZN',
  'items': [
    {
      'product_id': 100,
      'name': 'Pizza Margherita',
      'quantity': 2,
      'options': [
        {'id': 11, 'name': 'Grande'},
      ],
      'unit_price_minor': 45000,
      'line_total_minor': 90000,
    },
  ],
  'items_subtotal_minor': 90000,
  'delivery': {'distance_m': 2300, 'lines': [], 'adjustment': null, 'fee_minor': 15782},
  'total_minor': 105782,
  'expires_at': '2026-12-15T12:10:00+00:00',
  'is_expired': false,
};

const orderJson = {
  'id': 9,
  'number': 'YF-000009',
  'status': 'pending_partner',
  'payment_status': 'pending',
  'payment_method': 'cash',
  'store': {'id': 1, 'name': 'Pizzaria Beira'},
  'currency': 'MZN',
  'items': [
    {
      'product_id': 100,
      'name': 'Pizza Margherita',
      'quantity': 2,
      'options': ['Grande'],
      'unit_price_minor': 45000,
      'line_total_minor': 90000,
    },
  ],
  'items_subtotal_minor': 90000,
  'delivery_fee_minor': 15782,
  'total_minor': 105782,
  'destination': {'neighborhood': 'Macuti', 'reference_point': 'Portão azul'},
  'notes': null,
  'estimated_prep_minutes': null,
  'placed_at': '2026-12-15T12:00:00+00:00',
  'timeline': [
    {'status': 'pending_partner', 'at': '2026-12-15T12:00:00+00:00', 'by': 'customer', 'reason': null},
  ],
};

void main() {
  OrderRepository repo(FakeHttpAdapter adapter) => OrderRepository(
    ApiClient(createDio(baseUrl: 'http://api.test/api/v1', adapter: adapter)),
  );

  test('quote sends ids and quantities, never prices', () async {
    final adapter = FakeHttpAdapter((_) async => jsonResponse({'data': quoteJson}, 201));

    final quote = await repo(adapter).quote(
      storeId: 1,
      addressId: 7,
      lines: const [
        CartLine(
          productId: 100,
          name: 'Pizza',
          currency: 'MZN',
          unitPriceMinor: 45000,
          quantity: 2,
          optionIds: [11],
        ),
      ],
    );

    final body = adapter.requests.single.data as Map;
    expect(body['store_id'], 1);
    expect(body['address_id'], 7);
    expect((body['items'] as List).single, {
      'product_id': 100,
      'quantity': 2,
      'option_ids': [11],
    });
    expect(body.toString().contains('price'), false);

    expect(quote.id, '01JABCDEF');
    expect(quote.totalMinor, 105782);
    expect(quote.deliveryFeeMinor, 15782);
    expect(quote.items.single.optionNames, ['Grande']);
    expect(quote.expiresAt, DateTime.utc(2026, 12, 15, 12, 10));
  });

  test('a quote expires exactly at its expiry instant', () {
    final quote = Quote.fromJson(quoteJson);

    expect(quote.isExpiredAt(DateTime.utc(2026, 12, 15, 12, 9, 59)), false);
    expect(quote.isExpiredAt(DateTime.utc(2026, 12, 15, 12, 10)), true);
  });

  test('place sends the idempotency key as a header and no prices', () async {
    final adapter = FakeHttpAdapter((_) async => jsonResponse({'data': orderJson}, 201));

    final order = await repo(adapter).place(
      quoteId: '01JABCDEF',
      idempotencyKey: 'chave-0001-abcd',
      notes: '  sem picante ',
    );

    final request = adapter.requests.single;
    expect(request.headers['Idempotency-Key'], 'chave-0001-abcd');
    expect(request.data, {
      'quote_id': '01JABCDEF',
      'payment_method': 'cash',
      'notes': 'sem picante',
    });
    expect(order.number, 'YF-000009');
    expect(order.storeName, 'Pizzaria Beira');
    expect(order.items.single.optionNames, ['Grande']);
    expect(order.timeline.single.status, 'pending_partner');
  });

  test('an expired quote surfaces as quote_expired', () async {
    final adapter = FakeHttpAdapter(
      (_) async => jsonResponse({
        'error': {'code': 'quote_expired', 'message': 'O preço expirou.'},
      }, 410),
    );

    await expectLater(
      repo(adapter).place(quoteId: 'x', idempotencyKey: 'chave-0001-abcd'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'quote_expired')),
    );
  });

  test('list asks only for active orders when told to', () async {
    final adapter = FakeHttpAdapter(
      (_) async => jsonResponse({'data': [orderJson], 'meta': {'page': 1}}, 200),
    );

    final orders = await repo(adapter).list(active: true);

    expect(adapter.requests.single.queryParameters['active'], 1);
    expect(orders.single.isActive, true);
    expect(orders.single.canCancel, true);
  });

  test('order states: who can cancel, what is still active', () {
    Order withStatus(String s) => Order.fromJson({...orderJson, 'status': s});

    expect(withStatus('accepted').canCancel, false);
    expect(withStatus('awaiting_payment').canCancel, true);
    expect(withStatus('completed').isActive, false);
    expect(withStatus('cancelled').isActive, false);
    expect(withStatus('preparing').isActive, true);
    expect(orderStatusLabel('ready_for_pickup'), 'Pronto para recolha');
    expect(orderStatusLabel('desconhecido'), 'Em curso');
  });

  test('times are shown in Maputo time (UTC+2)', () {
    final instant = DateTime.utc(2026, 12, 15, 22, 30);

    expect(formatTime(instant), '00:30');
    expect(formatDateTime(instant), '16/12/2026 00:30');
  });
}
