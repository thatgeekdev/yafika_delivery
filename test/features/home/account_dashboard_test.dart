import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/app.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/core/location/location_service.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/features/cart/data/cart_store.dart';
import 'package:yafika_delivery/features/catalog/data/catalog_repository.dart';
import 'package:yafika_delivery/features/courier/data/application_repository.dart';
import 'package:yafika_delivery/features/courier/data/courier_models.dart';
import 'package:yafika_delivery/features/courier/data/courier_repository.dart';
import 'package:yafika_delivery/features/home/account_dashboard.dart';
import 'package:yafika_delivery/features/order/data/order_repository.dart';

import '../../support/catalog_fakes.dart';
import '../../support/courier_fakes.dart';
import '../../support/order_fakes.dart';
import '../../support/screen.dart';
import '../../support/session_fakes.dart';

Future<void> pumpCustomerAccount(WidgetTester tester, FakeOrderRepository orders) async {
  useTallScreen(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appFlavorProvider.overrideWithValue(AppFlavor.cliente),
        sessionControllerProvider.overrideWith(() => FakeSession(const SignedIn(testUser))),
        catalogRepositoryProvider.overrideWithValue(FakeCatalogRepository()),
        cartStoreProvider.overrideWithValue(InMemoryCartStore()),
        orderRepositoryProvider.overrideWithValue(orders),
      ],
      child: const YafikaApp(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('tab-account')));
  await tester.pumpAndSettle();
}

Finder inside(String key, String text) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.text(text));

void main() {
  group('OrderStats', () {
    test('counts orders by outcome and sums only what was delivered', () {
      final stats = OrderStats.from([
        testOrder(id: 1, status: 'completed', totalMinor: 100000),
        testOrder(id: 2, status: 'completed', totalMinor: 50000),
        testOrder(id: 3, status: 'preparing', totalMinor: 70000),
        testOrder(id: 4, status: 'cancelled', totalMinor: 30000),
        testOrder(id: 5, status: 'rejected', totalMinor: 20000),
      ]);

      expect(stats.total, 5);
      expect(stats.delivered, 2);
      expect(stats.active, 1);
      expect(stats.cancelled, 2);
      expect(stats.spentMinor, 150000);
    });

    test('lists the three newest orders first and finds the favourite store', () {
      final stats = OrderStats.from([
        testOrder(id: 1, storeName: 'Padaria Central', placedAt: DateTime.utc(2026, 12, 1)),
        testOrder(id: 2, placedAt: DateTime.utc(2026, 12, 4)),
        testOrder(id: 3, placedAt: DateTime.utc(2026, 12, 3)),
        testOrder(id: 4, placedAt: DateTime.utc(2026, 12, 2)),
      ]);

      expect([for (final o in stats.recent) o.id], [2, 3, 4]);
      expect(stats.favoriteStore, 'Pizzaria Beira');
      expect(stats.favoriteCount, 3);
    });

    test('is empty-safe', () {
      final stats = OrderStats.from(const []);

      expect(stats.total, 0);
      expect(stats.spentMinor, 0);
      expect(stats.favoriteStore, isNull);
      expect(stats.recent, isEmpty);
    });
  });

  group('customer account', () {
    testWidgets('shows the summary of the orders made', (tester) async {
      await pumpCustomerAccount(
        tester,
        FakeOrderRepository()
          ..orders = [
            testOrder(id: 1, status: 'completed', totalMinor: 100000),
            testOrder(id: 2, status: 'completed', totalMinor: 50000),
            testOrder(id: 3, status: 'preparing'),
          ],
      );

      expect(find.byKey(const Key('customer-dashboard')), findsOneWidget);
      expect(inside('stat-orders', '3'), findsOneWidget);
      expect(inside('stat-delivered', '2'), findsOneWidget);
      expect(inside('stat-active', '1'), findsOneWidget);
      expect(inside('stat-spent', '1 500,00 MT'), findsOneWidget);
      expect(find.byKey(const Key('stat-favorite')), findsOneWidget);
      expect(find.byKey(const Key('account-order-3')), findsOneWidget);
    });

    testWidgets('"Ver todos" goes to the orders tab', (tester) async {
      await pumpCustomerAccount(tester, FakeOrderRepository()..orders = [testOrder()]);

      await tester.ensureVisible(find.byKey(const Key('dashboard-all-orders')));
      await tester.tap(find.byKey(const Key('dashboard-all-orders')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('customer-dashboard')), findsNothing);
      expect(find.byKey(const Key('home-greeting')), findsNothing);
    });

    testWidgets('a recent order opens its detail', (tester) async {
      final repo = FakeOrderRepository()..orders = [testOrder()];
      await pumpCustomerAccount(tester, repo);

      await tester.ensureVisible(find.byKey(const Key('account-order-9')));
      await tester.tap(find.byKey(const Key('account-order-9')));
      await tester.pumpAndSettle();

      expect(repo.getCalls, greaterThan(0));
    });

    testWidgets('invites a customer without orders to see the stores', (tester) async {
      await pumpCustomerAccount(tester, FakeOrderRepository());

      expect(find.byKey(const Key('dashboard-message')), findsOneWidget);
      expect(find.byKey(const Key('customer-dashboard')), findsNothing);

      await tester.tap(find.byKey(const Key('dashboard-browse')));
      await tester.pumpAndSettle();

      expect(find.text('Pizzaria Beira'), findsOneWidget);
    });

    testWidgets('a failure shows a friendly message and a retry that works', (tester) async {
      final repo = FakeOrderRepository()
        ..orders = [testOrder()]
        ..listError = const ApiException(code: 'server_error', message: 'Falhou', statusCode: 500);
      await pumpCustomerAccount(tester, repo);

      expect(find.text('Não foi possível carregar o seu resumo.'), findsOneWidget);
      expect(find.text('Falhou'), findsNothing);

      repo.listError = null;
      await tester.tap(find.byKey(const Key('dashboard-retry')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('customer-dashboard')), findsOneWidget);
    });
  });

  group('courier account', () {
    testWidgets('shows what was earned and delivered', (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appFlavorProvider.overrideWithValue(AppFlavor.entregador),
            sessionControllerProvider.overrideWith(() => FakeSession(const SignedIn(courierUser))),
            courierRepositoryProvider.overrideWithValue(
              FakeCourierRepository(
                online: true,
                earningsData: const Earnings(
                  currency: 'MZN',
                  todayMinor: 15000,
                  weekMinor: 21000,
                  days: [
                    EarningsDay(date: '2026-12-16', deliveries: 2, amountMinor: 15000),
                    EarningsDay(date: '2026-12-15', deliveries: 3, amountMinor: 6000),
                  ],
                ),
              ),
            ),
            applicationRepositoryProvider.overrideWithValue(FakeApplicationRepository()),
            locationServiceProvider.overrideWithValue(FakeLocation()),
          ],
          child: const YafikaApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tab-account')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('courier-dashboard')), findsOneWidget);
      expect(inside('stat-today', '150,00 MT'), findsOneWidget);
      expect(inside('stat-week', '210,00 MT'), findsOneWidget);
      expect(inside('stat-deliveries-week', '5'), findsOneWidget);
      expect(find.byKey(const Key('customer-dashboard')), findsNothing);
    });
  });
}
