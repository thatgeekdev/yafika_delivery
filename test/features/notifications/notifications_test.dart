import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/app.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/core/network/api_client.dart';
import 'package:yafika_delivery/core/network/dio_factory.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/features/address/data/address_repository.dart';
import 'package:yafika_delivery/features/cart/data/cart_store.dart';
import 'package:yafika_delivery/features/catalog/data/catalog_repository.dart';
import 'package:yafika_delivery/features/notifications/data/notification_models.dart';
import 'package:yafika_delivery/features/notifications/data/notification_repository.dart';
import 'package:yafika_delivery/features/order/data/order_repository.dart';

import '../../support/address_fakes.dart';
import '../../support/catalog_fakes.dart';
import '../../support/fake_http_adapter.dart';
import '../../support/notification_fakes.dart';
import '../../support/order_fakes.dart';
import '../../support/session_fakes.dart';
import '../../support/screen.dart';

Future<void> pumpAccount(
  WidgetTester tester, {
  required FakeNotificationRepository notifications,
  FakeOrderRepository? orders,
}) async {
  useTallScreen(tester);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appFlavorProvider.overrideWithValue(AppFlavor.cliente),
        sessionControllerProvider.overrideWith(() => FakeSession(const SignedIn(testUser))),
        catalogRepositoryProvider.overrideWithValue(FakeCatalogRepository()),
        cartStoreProvider.overrideWithValue(InMemoryCartStore()),
        addressRepositoryProvider.overrideWithValue(FakeAddressRepository()),
        orderRepositoryProvider.overrideWithValue(orders ?? (FakeOrderRepository()..orders = [testOrder()])),
        notificationRepositoryProvider.overrideWithValue(notifications),
      ],
      child: const YafikaApp(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('open-account')));
  await tester.pumpAndSettle();
}

void main() {
  group('model', () {
    test('reads the order a notification is about', () {
      final n = AppNotification.fromJson({
        'id': '01ABC',
        'type': 'order_ready',
        'title': 'Pedido pronto',
        'body': 'O pedido YF-000009 está pronto.',
        'data': {'order_id': 9},
        'read_at': null,
        'created_at': '2026-12-15T12:00:00+00:00',
      });

      expect(n.orderId, 9);
      expect(n.isRead, isFalse);
      expect(n.createdAt, DateTime.utc(2026, 12, 15, 12));
    });

    test('an empty data object means no order', () {
      final n = AppNotification.fromJson({
        'id': '01ABD',
        'type': 'offer_received',
        'title': 'Nova entrega',
        'body': 'Tem uma nova oferta.',
        'data': {},
        'read_at': '2026-12-15T12:05:00+00:00',
        'created_at': '2026-12-15T12:00:00+00:00',
      });

      expect(n.orderId, isNull);
      expect(n.isRead, isTrue);
    });
  });

  group('repository', () {
    test('reads the list and the unread count from the meta', () async {
      final adapter = FakeHttpAdapter(
        (_) async => jsonResponse({
          'data': [
            {
              'id': '01ABC',
              'type': 'order_accepted',
              'title': 'Pedido aceite',
              'body': 'Corpo',
              'data': {'order_id': 9},
              'read_at': null,
              'created_at': '2026-12-15T12:00:00+00:00',
            },
          ],
          'meta': {'page': 1, 'per_page': 50, 'total': 1, 'unread_count': 3},
        }, 200),
      );
      final repo = NotificationRepository(
        ApiClient(createDio(baseUrl: 'http://api.test/api/v1', adapter: adapter)),
      );

      final page = await repo.list();

      expect(page.items, hasLength(1));
      expect(page.unreadCount, 3);
      expect(adapter.requests.single.path, '/me/notifications');
    });

    test('marks one and all as read', () async {
      final adapter = FakeHttpAdapter((_) async => jsonResponse({'data': {'marked': 1}}, 200));
      final repo = NotificationRepository(
        ApiClient(createDio(baseUrl: 'http://api.test/api/v1', adapter: adapter)),
      );

      await repo.markRead('01ABC');
      await repo.markAllRead();

      expect(adapter.requests.map((r) => r.path), ['/me/notifications/01ABC/read', '/me/notifications/read-all']);
    });
  });

  group('screen', () {
    testWidgets('shows the unread count on the account screen', (tester) async {
      await pumpAccount(
        tester,
        notifications: FakeNotificationRepository([
          testNotification(id: 'A'),
          testNotification(id: 'B'),
          testNotification(id: 'C', read: true),
        ]),
      );

      expect(find.byKey(const Key('home-notifications')), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('opening one marks it read and goes to its order', (tester) async {
      final repo = FakeNotificationRepository([testNotification(id: 'A')]);
      await pumpAccount(tester, notifications: repo);

      await tester.tap(find.byKey(const Key('home-notifications')));
      await tester.pumpAndSettle();
      expect(find.text('Pedido aceite'), findsOneWidget);

      await tester.tap(find.byKey(const Key('notification-A')));
      await tester.pumpAndSettle();

      expect(repo.markedRead, ['A']);
      // The order detail of YF-000009.
      expect(find.text('YF-000009'), findsWidgets);
    });

    testWidgets('marks all as read', (tester) async {
      final repo = FakeNotificationRepository([testNotification(id: 'A'), testNotification(id: 'B')]);
      await pumpAccount(tester, notifications: repo);

      await tester.tap(find.byKey(const Key('home-notifications')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('read-all')));
      await tester.pumpAndSettle();

      expect(repo.markAllCalls, 1);
      expect(find.byKey(const Key('read-all')), findsNothing);
    });

    testWidgets('says so when there is nothing', (tester) async {
      await pumpAccount(tester, notifications: FakeNotificationRepository());

      await tester.tap(find.byKey(const Key('home-notifications')));
      await tester.pumpAndSettle();

      expect(find.text('Ainda não tem notificações.'), findsOneWidget);
    });
  });
}
