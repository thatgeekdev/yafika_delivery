import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/app.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/core/launch/url_opener.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/features/address/data/address_repository.dart';
import 'package:yafika_delivery/features/cart/data/cart_store.dart';
import 'package:yafika_delivery/features/catalog/data/catalog_repository.dart';
import 'package:yafika_delivery/features/order/data/order_models.dart';
import 'package:yafika_delivery/features/order/data/order_repository.dart';

import '../../support/address_fakes.dart';
import '../../support/catalog_fakes.dart';
import '../../support/order_fakes.dart';
import '../../support/session_fakes.dart';

class FakeUrlOpener implements UrlOpener {
  final List<String> opened = [];

  @override
  Future<bool> open(String url) async {
    opened.add(url);
    return true;
  }
}

/// Opens the detail of order 9 through the account tab, like a customer would.
Future<FakeUrlOpener> pumpDetail(WidgetTester tester, FakeOrderRepository orders) async {
  final opener = FakeUrlOpener();

  // Tall, so the whole detail is on screen without scrolling.
  await tester.binding.setSurfaceSize(const Size(800, 2600));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appFlavorProvider.overrideWithValue(AppFlavor.cliente),
        sessionControllerProvider.overrideWith(() => FakeSession(const SignedIn(testUser))),
        catalogRepositoryProvider.overrideWithValue(FakeCatalogRepository()),
        cartStoreProvider.overrideWithValue(InMemoryCartStore()),
        addressRepositoryProvider.overrideWithValue(FakeAddressRepository()),
        orderRepositoryProvider.overrideWithValue(orders),
        urlOpenerProvider.overrideWithValue(opener),
      ],
      child: const YafikaApp(),
    ),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(const Key('open-account')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('home-orders')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('order-9')));
  await tester.pumpAndSettle();

  return opener;
}

Map<String, Object?> splitJson({String products = 'confirmed'}) => {
  'pay_to': {
    'store_name': 'Pizzaria Beira',
    'mpesa_number': '+258841112223',
    'mpesa_holder': 'Pizzaria Beira Lda',
  },
  'parts': [
    {
      'kind': 'products',
      'label': 'Produtos, pagos à loja',
      'payee': 'Pizzaria Beira',
      'method': 'mpesa',
      'amount_minor': 90000,
      'status': products,
      'reference': 'CGH7K2L9P4',
      'rejection_note': null,
      'confirmed_at': null,
      'receipt_number': 'YF-2026-000001',
    },
    {
      'kind': 'delivery',
      'label': 'Entrega, paga ao entregador',
      'payee': 'Entregador',
      'method': 'cash',
      'amount_minor': 15782,
      'status': 'pending',
      'reference': null,
      'rejection_note': null,
      'confirmed_at': null,
      'receipt_number': null,
    },
  ],
};

void main() {
  group('model', () {
    Order parse(Map<String, Object?> split) => Order.fromJson({
      'id': 9,
      'number': 'YF-000009',
      'status': 'pending_partner',
      'payment_status': 'pending',
      'payment_method': 'direct',
      'currency': 'MZN',
      'items_subtotal_minor': 90000,
      'delivery_fee_minor': 15782,
      'total_minor': 105782,
      'placed_at': '2026-12-15T12:00:00+00:00',
      'payment_split': split,
    });

    test('reads the two payments and who receives each', () {
      final order = parse(splitJson());
      final split = order.paymentSplit!;

      expect(order.isDirectPayment, true);
      expect(split.mpesaNumber, '+258841112223');
      expect(split.products!.amountMinor, 90000);
      expect(split.products!.method, 'mpesa');
      expect(split.delivery!.amountMinor, 15782);
      expect(split.delivery!.method, 'cash');
    });

    test('the customer cannot cancel once the store confirmed the payment', () {
      expect(parse(splitJson(products: 'confirmed')).canCancel, false);
      expect(parse(splitJson(products: 'pending')).canCancel, true);
      expect(parse(splitJson(products: 'submitted')).canCancel, true);
    });

    test('an order without a split is a plain cash order', () {
      final order = Order.fromJson({
        'id': 9,
        'number': 'YF-000009',
        'status': 'pending_partner',
        'payment_method': 'cash',
        'items_subtotal_minor': 1,
        'delivery_fee_minor': 1,
        'total_minor': 2,
        'placed_at': '2026-12-15T12:00:00+00:00',
      });

      expect(order.paymentSplit, isNull);
      expect(order.isDirectPayment, false);
    });

    test('a receipt keeps its number, amount and printable link', () {
      final receipt = OrderReceipt.fromJson({
        'number': 'YF-2026-000001',
        'kind': 'products',
        'label': 'Produtos, pagos à loja',
        'order_number': 'YF-000009',
        'payer_name': 'Maria Joaquina',
        'payee_name': 'Pizzaria Beira',
        'amount_minor': 90000,
        'currency': 'MZN',
        'method': 'mpesa',
        'reference': 'CGH7K2L9P4',
        'issued_at': '2026-12-15T12:05:00+00:00',
        'print_url': 'https://yafika.test/comprovativos/1?signature=abc',
      });

      expect(receipt.number, 'YF-2026-000001');
      expect(receipt.amountMinor, 90000);
      expect(receipt.printUrl, startsWith('https://'));
    });
  });

  group('order detail', () {
    testWidgets('shows the products and the delivery as two separate payments', (tester) async {
      await pumpDetail(tester, FakeOrderRepository()..orders = [testDirectOrder()]);

      expect(find.byKey(const Key('payment-section')), findsOneWidget);
      expect(find.byKey(const Key('payment-products')), findsOneWidget);
      expect(find.byKey(const Key('payment-delivery')), findsOneWidget);
      expect(find.text('Paga à loja Pizzaria Beira'), findsOneWidget);
      expect(find.text('Paga ao entregador'), findsOneWidget);
      expect(find.text('Falta pagar os produtos à loja.'), findsOneWidget);
    });

    testWidgets('shows the store M-Pesa number, holder and amount to send', (tester) async {
      await pumpDetail(tester, FakeOrderRepository()..orders = [testDirectOrder()]);

      expect(find.text('+258841112223'), findsOneWidget);
      expect(find.text('Pizzaria Beira Lda'), findsOneWidget);
      expect(find.byKey(const Key('payment-copy-number')), findsOneWidget);
      expect(find.byKey(const Key('payment-copy-amount')), findsOneWidget);
    });

    testWidgets('copying the number says so', (tester) async {
      await pumpDetail(tester, FakeOrderRepository()..orders = [testDirectOrder()]);

      await tester.tap(find.byKey(const Key('payment-copy-number')));
      await tester.pump();

      expect(find.text('Número copiado.'), findsOneWidget);
    });

    testWidgets('a reference that is too short is not sent', (tester) async {
      final repo = FakeOrderRepository()..orders = [testDirectOrder()];
      await pumpDetail(tester, repo);

      await tester.enterText(find.byKey(const Key('payment-reference')), 'ab');
      await tester.tap(find.byKey(const Key('payment-reference-send')));
      await tester.pumpAndSettle();

      expect(repo.references, isEmpty);
      expect(find.text('A referência tem 6 a 30 letras ou números.'), findsOneWidget);
    });

    testWidgets('sends the reference in capitals and then waits for the store', (tester) async {
      final repo = FakeOrderRepository()..orders = [testDirectOrder()];
      await pumpDetail(tester, repo);

      await tester.enterText(find.byKey(const Key('payment-reference')), 'cgh7k2l9p4');
      await tester.tap(find.byKey(const Key('payment-reference-send')));
      await tester.pumpAndSettle();

      expect(repo.references.single, (orderId: 9, reference: 'CGH7K2L9P4'));
      expect(find.byKey(const Key('payment-reference-sent')), findsOneWidget);
      expect(find.text('A loja está a confirmar o seu pagamento.'), findsOneWidget);
      expect(find.byKey(const Key('payment-reference')), findsNothing);
    });

    testWidgets('shows the server message when the reference was already used', (tester) async {
      final repo = FakeOrderRepository()
        ..orders = [testDirectOrder()]
        ..referenceError = const ApiException(
          code: 'reference_already_used',
          message: 'Esta referência já foi usada noutro pedido.',
          statusCode: 409,
        );
      await pumpDetail(tester, repo);

      await tester.enterText(find.byKey(const Key('payment-reference')), 'CGH7K2L9P4');
      await tester.tap(find.byKey(const Key('payment-reference-send')));
      await tester.pumpAndSettle();

      expect(find.text('Esta referência já foi usada noutro pedido.'), findsOneWidget);
    });

    testWidgets('when the store did not find the payment the customer can correct it', (tester) async {
      await pumpDetail(
        tester,
        FakeOrderRepository()
          ..orders = [
            testDirectOrder(
              products: 'rejected',
              reference: 'ABC123',
              rejectionNote: 'valor diferente',
            ),
          ],
      );

      expect(find.byKey(const Key('payment-rejected')), findsOneWidget);
      expect(find.textContaining('valor diferente'), findsOneWidget);
      expect(find.byKey(const Key('payment-reference')), findsOneWidget);
    });

    testWidgets('after the store confirms: receipt shown, no more input, no cancelling', (tester) async {
      final repo = FakeOrderRepository()
        ..orders = [testDirectOrder(status: 'accepted', products: 'confirmed', reference: 'CGH7K2L9P4')]
        ..receiptsToReturn = [testReceipt()];
      final opener = await pumpDetail(tester, repo);

      expect(find.text('Comprovativo YF-2026-000001'), findsOneWidget);
      expect(find.byKey(const Key('payment-reference')), findsNothing);
      expect(find.byKey(const Key('cancel-order')), findsNothing);

      await tester.tap(find.byKey(const Key('receipts-open')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('receipt-YF-2026-000001')), findsOneWidget);

      await tester.tap(find.byKey(const Key('receipt-open-YF-2026-000001')));
      await tester.pumpAndSettle();
      expect(opener.opened.single, testReceipt().printUrl);
    });

    testWidgets('a cash order has no split and keeps the old wording', (tester) async {
      await pumpDetail(tester, FakeOrderRepository()..orders = [testOrder()]);

      expect(find.byKey(const Key('payment-section')), findsNothing);
      expect(find.text('Pagamento: numerário na entrega'), findsOneWidget);
    });
  });
}
