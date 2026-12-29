import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/app.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/features/address/data/address_repository.dart';
import 'package:yafika_delivery/features/cart/data/cart_store.dart';
import 'package:yafika_delivery/features/catalog/data/catalog_repository.dart';
import 'package:yafika_delivery/features/order/data/order_models.dart';
import 'package:yafika_delivery/features/order/data/order_repository.dart';
import 'package:yafika_delivery/features/order/presentation/order_providers.dart';

import '../../support/address_fakes.dart';
import '../../support/catalog_fakes.dart';
import '../../support/order_fakes.dart';
import '../../support/session_fakes.dart';
import '../../support/screen.dart';

Future<void> pumpOrders(
  WidgetTester tester,
  FakeOrderRepository orders,
) async {
  useTallScreen(tester);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appFlavorProvider.overrideWithValue(AppFlavor.cliente),
        sessionControllerProvider.overrideWith(() => FakeSession(const SignedIn(testUser))),
        catalogRepositoryProvider.overrideWithValue(FakeCatalogRepository()),
        cartStoreProvider.overrideWithValue(InMemoryCartStore()),
        addressRepositoryProvider.overrideWithValue(FakeAddressRepository()),
        orderRepositoryProvider.overrideWithValue(orders),
      ],
      child: const YafikaApp(),
    ),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(const Key('open-account')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('home-orders')));
  await tester.pumpAndSettle();
}

String status(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('order-status'))).data!;

void main() {
  testWidgets('shows the orders with number, store, status and total', (tester) async {
    await pumpOrders(
      tester,
      FakeOrderRepository()..orders = [testOrder(id: 9), testOrder(id: 8, status: 'completed')],
    );

    expect(find.textContaining('YF-000009'), findsOneWidget);
    expect(find.textContaining('A aguardar a loja'), findsOneWidget);
    expect(find.textContaining('Entregue'), findsOneWidget);
    expect(find.text('1 057,82 MT'), findsNWidgets(2));
  });

  testWidgets('no orders yet shows a friendly message', (tester) async {
    await pumpOrders(tester, FakeOrderRepository());

    expect(find.text('Ainda não fez nenhum pedido.'), findsOneWidget);
  });

  testWidgets('the detail shows the timeline, items and totals', (tester) async {
    final repo = FakeOrderRepository()
      ..orders = [
        testOrder(
          status: 'accepted',
          timeline: [
            TimelineEntry(status: 'pending_partner', at: DateTime.utc(2026, 12, 15, 12)),
            TimelineEntry(status: 'accepted', at: DateTime.utc(2026, 12, 15, 12, 3)),
          ],
        ),
      ];
    await pumpOrders(tester, repo);

    await tester.tap(find.byKey(const Key('order-9')));
    await tester.pumpAndSettle();

    expect(status(tester), 'Aceite pela loja');
    expect(find.text('2× Pizza Margherita (Grande)'), findsOneWidget);
    expect(find.text('15/12/2026 14:03'), findsOneWidget);
    expect(find.byKey(const Key('cancel-order')), findsNothing);
  });

  testWidgets('an active order refreshes by itself every 15 seconds', (tester) async {
    final repo = FakeOrderRepository()..orders = [testOrder()];
    await pumpOrders(tester, repo);
    await tester.tap(find.byKey(const Key('order-9')));
    await tester.pumpAndSettle();

    expect(status(tester), 'A aguardar a loja');
    final calls = repo.getCalls;

    // The store accepts; the customer does nothing.
    repo.current = testOrder(status: 'preparing');
    await tester.pump(orderRefreshInterval);
    await tester.pumpAndSettle();

    expect(repo.getCalls, greaterThan(calls));
    expect(status(tester), 'Em preparação');
  });

  testWidgets('a finished order stops refreshing', (tester) async {
    final repo = FakeOrderRepository()..orders = [testOrder(status: 'completed')];
    await pumpOrders(tester, repo);
    await tester.tap(find.byKey(const Key('order-9')));
    await tester.pumpAndSettle();
    final calls = repo.getCalls;

    await tester.pump(orderRefreshInterval * 3);
    await tester.pumpAndSettle();

    expect(repo.getCalls, calls);
  });

  testWidgets('cancelling needs a reason and updates the status', (tester) async {
    final repo = FakeOrderRepository()..orders = [testOrder()];
    await pumpOrders(tester, repo);
    await tester.tap(find.byKey(const Key('order-9')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('cancel-order')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('cancel-confirm')));
    await tester.pump();
    expect(find.textContaining('Escreva o motivo'), findsOneWidget);
    expect(repo.cancelled, isEmpty);

    await tester.enterText(find.byKey(const Key('cancel-reason')), 'Pedi por engano');
    await tester.tap(find.byKey(const Key('cancel-confirm')));
    await tester.pumpAndSettle();

    expect(repo.cancelled, ['Pedi por engano']);
    expect(status(tester), 'Cancelado');
    expect(find.byKey(const Key('cancel-order')), findsNothing);
  });
}
