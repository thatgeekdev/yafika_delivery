import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/app.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/core/location/location_service.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/features/cart/data/cart_store.dart';
import 'package:yafika_delivery/features/cart/domain/cart.dart';
import 'package:yafika_delivery/features/catalog/data/catalog_repository.dart';
import 'package:yafika_delivery/features/courier/data/application_repository.dart';
import 'package:yafika_delivery/features/courier/data/courier_models.dart';
import 'package:yafika_delivery/features/courier/data/courier_repository.dart';
import 'package:yafika_delivery/features/order/data/order_repository.dart';

import '../../support/catalog_fakes.dart';
import '../../support/courier_fakes.dart';
import '../../support/order_fakes.dart';
import '../../support/screen.dart';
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

Future<void> pumpCustomer(
  WidgetTester tester, {
  SessionState session = const SignedIn(testUser),
  Cart cart = const Cart(),
}) async {
  useTallScreen(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appFlavorProvider.overrideWithValue(AppFlavor.cliente),
        sessionControllerProvider.overrideWith(() => FakeSession(session)),
        catalogRepositoryProvider.overrideWithValue(FakeCatalogRepository()),
        cartStoreProvider.overrideWithValue(InMemoryCartStore(cart)),
        orderRepositoryProvider.overrideWithValue(FakeOrderRepository()),
      ],
      child: const YafikaApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> pumpCourier(
  WidgetTester tester, {
  SessionState session = const SignedIn(courierUser),
  FakeApplicationRepository? applications,
}) async {
  useTallScreen(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appFlavorProvider.overrideWithValue(AppFlavor.entregador),
        sessionControllerProvider.overrideWith(() => FakeSession(session)),
        courierRepositoryProvider.overrideWithValue(
          FakeCourierRepository(
            online: true,
            earningsData: const Earnings(
              currency: 'MZN',
              todayMinor: 15000,
              weekMinor: 21000,
              days: [EarningsDay(date: '2026-12-16', deliveries: 2, amountMinor: 15000)],
            ),
          ),
        ),
        applicationRepositoryProvider.overrideWithValue(applications ?? FakeApplicationRepository()),
        locationServiceProvider.overrideWithValue(FakeLocation()),
      ],
      child: const YafikaApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Finder inBar(String text) =>
    find.descendant(of: find.byKey(const Key('bottom-bar')), matching: find.text(text));

void main() {
  group('customer app', () {
    testWidgets('has the four tabs: Início, Pedidos, Carrinho, Conta', (tester) async {
      await pumpCustomer(tester);

      expect(find.byKey(const Key('bottom-bar')), findsOneWidget);
      for (final label in ['Início', 'Pedidos', 'Carrinho', 'Conta']) {
        expect(inBar(label), findsOneWidget);
      }
      // Starts on the stores.
      expect(find.text('Pizzaria Beira'), findsOneWidget);
    });

    testWidgets('each tab opens its own screen', (tester) async {
      await pumpCustomer(tester);

      await tester.tap(find.byKey(const Key('tab-orders')));
      await tester.pumpAndSettle();
      expect(find.text('Ainda não fez nenhum pedido.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('tab-cart')));
      await tester.pumpAndSettle();
      expect(find.text('O carrinho está vazio.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('tab-account')));
      await tester.pumpAndSettle();
      expect(find.text('Olá, Maria!'), findsOneWidget);

      await tester.tap(find.byKey(const Key('tab-home')));
      await tester.pumpAndSettle();
      expect(find.text('Pizzaria Beira'), findsOneWidget);
    });

    testWidgets('the cart tab shows how many items are in the cart', (tester) async {
      await pumpCustomer(tester, cart: savedCart);

      final badge = find.byKey(const Key('tab-cart-badge'));
      expect(badge, findsOneWidget);
      expect(find.descendant(of: badge, matching: find.text('2')), findsOneWidget);
    });

    testWidgets('an empty cart has no badge, and offers to see the stores', (tester) async {
      await pumpCustomer(tester);

      expect(find.byKey(const Key('tab-cart-badge')), findsNothing);

      await tester.tap(find.byKey(const Key('tab-cart')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cart-browse')));
      await tester.pumpAndSettle();

      expect(find.text('Pizzaria Beira'), findsOneWidget);
    });

    testWidgets('a visitor sees an invitation to sign in on the orders and account tabs', (
      tester,
    ) async {
      await pumpCustomer(tester, session: const SignedOut());

      await tester.tap(find.byKey(const Key('tab-orders')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sign-in-prompt-login')), findsOneWidget);

      await tester.tap(find.byKey(const Key('tab-account')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sign-in-prompt-login')), findsOneWidget);
    });
  });

  group('courier app', () {
    testWidgets('an approved courier has Início, Entrega, Ganhos and Conta', (tester) async {
      await pumpCourier(tester);

      for (final label in ['Início', 'Entrega', 'Ganhos', 'Conta']) {
        expect(inBar(label), findsOneWidget);
      }
      expect(find.byKey(const Key('courier-online')), findsOneWidget);
    });

    testWidgets('the earnings and account tabs open their screens', (tester) async {
      await pumpCourier(tester);

      await tester.tap(find.byKey(const Key('tab-earnings')));
      await tester.pumpAndSettle();
      expect(find.text('16/12/2026'), findsOneWidget);

      await tester.tap(find.byKey(const Key('tab-account')));
      await tester.pumpAndSettle();
      expect(find.text('Olá, João!'), findsOneWidget);
    });

    testWidgets('a courier still waiting for approval has no bottom bar', (tester) async {
      await pumpCourier(
        tester,
        session: const SignedIn(testUser),
        applications: FakeApplicationRepository(
          application: const CourierApplication(status: 'pending', vehicleType: 'mota'),
        ),
      );

      expect(find.byKey(const Key('application-pending')), findsOneWidget);
      expect(find.byKey(const Key('bottom-bar')), findsNothing);
    });

    testWidgets('the bar appears once the application is approved', (tester) async {
      await pumpCourier(
        tester,
        session: const SignedIn(testUser),
        applications: FakeApplicationRepository(
          application: const CourierApplication(status: 'approved', vehicleType: 'mota'),
        ),
      );

      expect(find.byKey(const Key('bottom-bar')), findsOneWidget);
    });
  });
}
