import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/app.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/features/address/data/address_repository.dart';
import 'package:yafika_delivery/features/cart/data/cart_store.dart';
import 'package:yafika_delivery/features/cart/domain/cart.dart';
import 'package:yafika_delivery/features/catalog/data/catalog_repository.dart';
import 'package:yafika_delivery/features/checkout/presentation/checkout_controller.dart';
import 'package:yafika_delivery/features/order/data/order_repository.dart';

import '../../support/address_fakes.dart';
import '../../support/catalog_fakes.dart';
import '../../support/order_fakes.dart';
import '../../support/session_fakes.dart';

const savedCart = Cart(
  storeId: 1,
  storeName: 'Pizzaria Beira',
  lines: [
    CartLine(
      productId: 100,
      name: 'Pizza Margherita',
      currency: 'MZN',
      unitPriceMinor: 35000,
      quantity: 2,
      optionIds: [11],
      optionNames: ['Grande'],
    ),
  ],
);

class Harness {
  Harness({
    required this.orders,
    required this.addresses,
    required this.cart,
    required this.clock,
  });

  final FakeOrderRepository orders;
  final FakeAddressRepository addresses;
  final InMemoryCartStore cart;
  DateTime clock;
  int keys = 0;
}

Future<Harness> pumpCheckout(
  WidgetTester tester, {
  FakeOrderRepository? orders,
  FakeAddressRepository? addresses,
}) async {
  final h = Harness(
    orders: orders ?? FakeOrderRepository(),
    addresses: addresses ?? FakeAddressRepository(),
    cart: InMemoryCartStore(savedCart),
    clock: DateTime.utc(2026, 12, 15, 12),
  );

  // Tall enough for the whole checkout (two ways of paying) without scrolling.
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appFlavorProvider.overrideWithValue(AppFlavor.cliente),
        sessionControllerProvider.overrideWith(() => FakeSession(const SignedIn(testUser))),
        catalogRepositoryProvider.overrideWithValue(FakeCatalogRepository()),
        cartStoreProvider.overrideWithValue(h.cart),
        addressRepositoryProvider.overrideWithValue(h.addresses),
        orderRepositoryProvider.overrideWithValue(h.orders),
        clockProvider.overrideWithValue(() => h.clock),
        idempotencyKeyGeneratorProvider.overrideWithValue(() => 'key-${++h.keys}-abcdefgh'),
      ],
      child: const YafikaApp(),
    ),
  );
  await tester.pumpAndSettle();

  // Store → product → cart → continue.
  await tester.tap(find.byKey(const Key('store-1')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('open-cart')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('cart-continue')));
  await tester.pumpAndSettle();

  return h;
}

String text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data!;

void main() {
  testWidgets('prices the cart for the default address with server values', (tester) async {
    final h = await pumpCheckout(tester);

    expect(find.text('Casa'), findsOneWidget);
    expect(h.orders.quoteCalls.single.addressId, 1);
    // The cart's own (indicative) prices are not what the screen shows.
    expect(text(tester, 'quote-total'), '1 057,82 MT');
    expect(find.text('2× Pizza Margherita (Grande)'), findsOneWidget);
    expect(find.text('Preço válido até às 01:00.'), findsOneWidget);
  });

  testWidgets('the quote request carries product ids and quantities only', (tester) async {
    final h = await pumpCheckout(tester);

    final line = h.orders.quoteCalls.single.lines.single;
    expect(line.productId, 100);
    expect(line.quantity, 2);
    expect(line.optionIds, [11]);
  });

  testWidgets('changing the address asks for a new price', (tester) async {
    final h = await pumpCheckout(tester);

    await tester.tap(find.byKey(const Key('change-address')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('address-2')));
    await tester.pumpAndSettle();

    expect(h.orders.quoteCalls.map((c) => c.addressId), [1, 2]);
    expect(find.text('Trabalho'), findsOneWidget);
  });

  testWidgets('confirming places one order with the quote id and clears the cart', (tester) async {
    final h = await pumpCheckout(tester);

    await tester.enterText(find.byKey(const Key('order-notes')), 'sem picante');
    await tester.tap(find.byKey(const Key('confirm-order')));
    await tester.pumpAndSettle();

    final call = h.orders.placeCalls.single;
    expect(call.quoteId, 'Q1');
    expect(call.notes, 'sem picante');
    expect(call.key, 'key-1-abcdefgh');
    expect(h.cart.saved.isEmpty, true);
    // And the customer lands on the new order.
    expect(find.text('YF-000009'), findsWidgets);
  });

  testWidgets('tapping Confirm twice creates a single order', (tester) async {
    final gate = Completer<void>();
    final h = await pumpCheckout(tester, orders: FakeOrderRepository()..placeGate = gate);

    final confirm = find.byKey(const Key('confirm-order'));
    await tester.tap(confirm);
    await tester.pump();
    await tester.tap(confirm, warnIfMissed: false);
    await tester.pump();

    gate.complete();
    await tester.pumpAndSettle();

    expect(h.orders.placeCalls, hasLength(1));
    expect(h.keys, 1);
  });

  testWidgets('retrying after a failure reuses the same idempotency key', (tester) async {
    final orders = FakeOrderRepository()
      ..placeErrors.add(
        const ApiException(
          code: 'network_error',
          message: 'Sem ligação ao servidor. Verifique a internet.',
        ),
      );
    final h = await pumpCheckout(tester, orders: orders);

    await tester.tap(find.byKey(const Key('confirm-order')));
    await tester.pumpAndSettle();
    expect(find.text('Sem ligação ao servidor. Verifique a internet.'), findsOneWidget);
    expect(h.cart.saved.isEmpty, false);

    await tester.tap(find.byKey(const Key('confirm-order')));
    await tester.pumpAndSettle();

    expect(h.orders.placeCalls.map((c) => c.key), ['key-1-abcdefgh', 'key-1-abcdefgh']);
    expect(h.cart.saved.isEmpty, true);
  });

  testWidgets('a server refusal (store closed) is shown and the cart is kept', (tester) async {
    final orders = FakeOrderRepository()
      ..placeErrors.add(
        const ApiException(
          code: 'store_closed',
          message: 'A loja está fechada de momento.',
          statusCode: 409,
        ),
      );
    final h = await pumpCheckout(tester, orders: orders);

    await tester.tap(find.byKey(const Key('confirm-order')));
    await tester.pumpAndSettle();

    expect(find.text('A loja está fechada de momento.'), findsOneWidget);
    expect(h.cart.saved.isEmpty, false);
  });

  testWidgets('a quote that expired on the server is repriced, not placed', (tester) async {
    final orders = FakeOrderRepository()
      ..placeErrors.add(
        const ApiException(code: 'quote_expired', message: 'O preço expirou.', statusCode: 410),
      );
    final h = await pumpCheckout(tester, orders: orders);

    orders.quoteToReturn = testQuote(id: 'Q2');
    await tester.tap(find.byKey(const Key('confirm-order')));
    await tester.pumpAndSettle();

    expect(h.orders.quoteCalls, hasLength(2));
    expect(find.textContaining('O preço expirou'), findsWidgets);

    await tester.tap(find.byKey(const Key('confirm-order')));
    await tester.pumpAndSettle();

    // New quote, new attempt, new key.
    expect(h.orders.placeCalls.map((c) => c.quoteId), ['Q1', 'Q2']);
    expect(h.orders.placeCalls.map((c) => c.key), ['key-1-abcdefgh', 'key-2-abcdefgh']);
  });

  testWidgets('an expired quote is never sent: the screen offers a new price', (tester) async {
    final orders = FakeOrderRepository(
      quote: testQuote(expiresAt: DateTime.utc(2026, 12, 15, 12, 10)),
    );
    final h = await pumpCheckout(tester, orders: orders);

    h.clock = DateTime.utc(2026, 12, 15, 12, 11);
    await tester.pump(const Duration(seconds: 6));

    expect(find.byKey(const Key('confirm-order')), findsNothing);
    expect(find.text('O preço expirou.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('refresh-quote')));
    await tester.pumpAndSettle();

    expect(h.orders.quoteCalls, hasLength(2));
    expect(h.orders.placeCalls, isEmpty);
  });

  testWidgets('without an address the customer is asked to add one', (tester) async {
    final h = await pumpCheckout(tester, addresses: FakeAddressRepository(const []));

    expect(find.byKey(const Key('checkout-add-address')), findsOneWidget);
    expect(h.orders.quoteCalls, isEmpty);
    expect(
      tester.widget<FilledButton>(find.byKey(const Key('confirm-order'))).onPressed,
      isNull,
    );
  });

  testWidgets('a pricing problem (outside the zone) is explained', (tester) async {
    final orders = FakeOrderRepository()
      ..quoteError = const ApiException(
        code: 'outside_zone',
        message: 'Esta morada está fora da zona de entrega.',
        statusCode: 409,
      );
    await pumpCheckout(tester, orders: orders);

    expect(find.text('Esta morada está fora da zona de entrega.'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byKey(const Key('confirm-order'))).onPressed,
      isNull,
    );
  });
  group('how to pay', () {
    testWidgets('by default the store gets the products and the courier the delivery', (tester) async {
      final h = await pumpCheckout(tester);

      expect(find.byKey(const Key('pay-direct-note')), findsOneWidget);
      expect(find.textContaining('à loja por M-Pesa: 900,00 MT'), findsOneWidget);
      expect(find.textContaining('ao entregador em numerário: 157,82 MT'), findsOneWidget);

      await tester.tap(find.byKey(const Key('confirm-order')));
      await tester.pumpAndSettle();

      expect(h.orders.paymentMethods, ['direct']);
    });

    testWidgets('the customer can choose to pay everything in cash instead', (tester) async {
      final h = await pumpCheckout(tester);

      await tester.tap(find.byKey(const Key('pay-cash')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pay-direct-note')), findsNothing);

      await tester.tap(find.byKey(const Key('confirm-order')));
      await tester.pumpAndSettle();

      expect(h.orders.paymentMethods, ['cash']);
    });

    testWidgets('a store without M-Pesa shows the server message and cash still works', (tester) async {
      final h = await pumpCheckout(tester);
      h.orders.placeErrors.add(
        const ApiException(
          code: 'store_payment_not_configured',
          message: 'Esta loja ainda não aceita pagamento à loja. Escolha outra forma ou outra loja.',
          statusCode: 409,
        ),
      );

      await tester.tap(find.byKey(const Key('confirm-order')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Esta loja ainda não aceita pagamento à loja'), findsOneWidget);

      await tester.tap(find.byKey(const Key('pay-cash')));
      await tester.pumpAndSettle();
      // A new way of paying is a new attempt: it gets its own idempotency key.
      await tester.tap(find.byKey(const Key('confirm-order')));
      await tester.pumpAndSettle();

      expect(h.orders.paymentMethods, ['direct', 'cash']);
      expect(h.orders.placeCalls.map((c) => c.key).toSet().length, 2);
    });
  });
}
