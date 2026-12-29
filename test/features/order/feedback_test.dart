import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/app.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/core/network/api_client.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/core/network/dio_factory.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/core/widgets/rating_badge.dart';
import 'package:yafika_delivery/features/address/data/address_repository.dart';
import 'package:yafika_delivery/features/cart/data/cart_store.dart';
import 'package:yafika_delivery/features/catalog/data/catalog_models.dart';
import 'package:yafika_delivery/features/catalog/data/catalog_repository.dart';
import 'package:yafika_delivery/features/notifications/data/notification_repository.dart';
import 'package:yafika_delivery/features/order/data/order_models.dart';
import 'package:yafika_delivery/features/order/data/order_repository.dart';

import '../../support/address_fakes.dart';
import '../../support/catalog_fakes.dart';
import '../../support/fake_http_adapter.dart';
import '../../support/notification_fakes.dart';
import '../../support/order_fakes.dart';
import '../../support/session_fakes.dart';
import '../../support/screen.dart';

Future<void> pumpOrder(WidgetTester tester, FakeOrderRepository repo) async {
  useTallScreen(tester);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appFlavorProvider.overrideWithValue(AppFlavor.cliente),
        sessionControllerProvider.overrideWith(() => FakeSession(const SignedIn(testUser))),
        catalogRepositoryProvider.overrideWithValue(FakeCatalogRepository()),
        cartStoreProvider.overrideWithValue(InMemoryCartStore()),
        addressRepositoryProvider.overrideWithValue(FakeAddressRepository()),
        orderRepositoryProvider.overrideWithValue(repo),
        notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository()),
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
}

void main() {
  group('store rating', () {
    test('reads the average and the count', () {
      final store = Store.fromJson({
        'id': 1,
        'name': 'Pizzaria Beira',
        'is_open': true,
        'is_paused': false,
        'accepting_orders': true,
        'rating_average': 4.3,
        'rating_count': 12,
      });

      expect(store.ratingAverage, 4.3);
      expect(store.ratingCount, 12);
    });

    test('a store nobody rated has no average', () {
      final store = Store.fromJson({
        'id': 1,
        'name': 'Pizzaria Beira',
        'is_open': true,
        'is_paused': false,
        'accepting_orders': true,
        'rating_average': null,
        'rating_count': 0,
      });

      expect(store.ratingAverage, isNull);
      expect(store.ratingCount, 0);
    });

    testWidgets('the badge uses the decimal comma, or says Novo', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Column(
            children: [
              RatingBadge(average: 4.3, count: 12),
              RatingBadge(average: null, count: 0),
            ],
          ),
        ),
      );

      expect(find.text('4,3 (12)'), findsOneWidget);
      expect(find.text('Novo'), findsOneWidget);
    });
  });

  group('repository', () {
    OrderRepository repo(FakeHttpAdapter adapter) => OrderRepository(
      ApiClient(createDio(baseUrl: 'http://api.test/api/v1', adapter: adapter)),
    );

    test('sends the stars and the comment, leaving out an empty courier rating', () async {
      final adapter = FakeHttpAdapter(
        (_) async => jsonResponse({
          'data': {'order_id': 9, 'store_rating': 5, 'courier_rating': null, 'comment': 'Óptimo'},
        }, 201),
      );

      final rating = await repo(adapter).rate(9, storeRating: 5, comment: ' Óptimo ');

      expect(rating.storeRating, 5);
      final sent = adapter.requests.single.data as Map;
      expect(sent, {'store_rating': 5, 'comment': 'Óptimo'});
    });

    test('a missing rating comes back as null', () async {
      final adapter = FakeHttpAdapter((_) async => jsonResponse({'data': null}, 200));

      expect(await repo(adapter).rating(9), isNull);
    });

    test('opens a help request with the category the API expects', () async {
      final adapter = FakeHttpAdapter(
        (_) async => jsonResponse({
          'data': {
            'id': 4,
            'order_id': 9,
            'category': 'missing_item',
            'description': 'Faltou a bebida',
            'status': 'open',
            'resolution': null,
          },
        }, 201),
      );

      final issue = await repo(adapter).openIssue(
        9,
        category: IssueCategory.missingItem,
        description: ' Faltou a bebida ',
      );

      expect(issue.status, 'open');
      expect(adapter.requests.single.path, '/orders/9/issues');
      expect(adapter.requests.single.data, {'category': 'missing_item', 'description': 'Faltou a bebida'});
    });
  });

  group('rating on the order screen', () {
    testWidgets('a delivered order asks for a rating and sends it', (tester) async {
      final repo = FakeOrderRepository()..orders = [testOrder(status: 'completed')];
      await pumpOrder(tester, repo);

      expect(find.byKey(const Key('rating-form')), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byKey(const Key('rating-send'))).onPressed, isNull);

      await tester.tap(find.byKey(const Key('store-star-5')));
      await tester.tap(find.byKey(const Key('courier-star-4')));
      await tester.enterText(find.byKey(const Key('rating-comment')), 'Chegou quente');
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('rating-send')));
      await tester.tap(find.byKey(const Key('rating-send')));
      await tester.pumpAndSettle();

      expect(repo.rated.single, (orderId: 9, storeRating: 5, courierRating: 4, comment: 'Chegou quente'));
      expect(find.byKey(const Key('rating-given')), findsOneWidget);
      expect(find.byKey(const Key('rating-form')), findsNothing);
    });

    testWidgets('an order already rated shows the rating, not the form', (tester) async {
      final repo = FakeOrderRepository()
        ..orders = [testOrder(status: 'completed')]
        ..ratingToReturn = const OrderRating(orderId: 9, storeRating: 4, comment: 'Bom');
      await pumpOrder(tester, repo);

      expect(find.byKey(const Key('rating-given')), findsOneWidget);
      expect(find.text('Bom'), findsOneWidget);
      expect(find.byKey(const Key('rating-form')), findsNothing);
    });

    testWidgets('an order still in progress is not rated yet', (tester) async {
      await pumpOrder(tester, FakeOrderRepository()..orders = [testOrder(status: 'preparing')]);

      expect(find.byKey(const Key('rating-form')), findsNothing);
    });

    testWidgets('a refused rating shows the reason and keeps the form', (tester) async {
      final repo = FakeOrderRepository()
        ..orders = [testOrder(status: 'completed')]
        ..rateError = const ApiException(
          code: 'rating_window_closed',
          message: 'O prazo para avaliar este pedido terminou.',
          statusCode: 409,
        );
      await pumpOrder(tester, repo);

      await tester.tap(find.byKey(const Key('store-star-3')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('rating-send')));
      await tester.tap(find.byKey(const Key('rating-send')));
      await tester.pumpAndSettle();

      expect(find.text('O prazo para avaliar este pedido terminou.'), findsOneWidget);
      expect(find.byKey(const Key('rating-form')), findsOneWidget);
    });
  });

  group('help on the order screen', () {
    testWidgets('sends a help request with category and text', (tester) async {
      final repo = FakeOrderRepository()..orders = [testOrder(status: 'completed')];
      await pumpOrder(tester, repo);

      await tester.ensureVisible(find.byKey(const Key('order-help')));
      await tester.tap(find.byKey(const Key('order-help')));
      await tester.pumpAndSettle();

      expect(tester.widget<FilledButton>(find.byKey(const Key('issue-send'))).onPressed, isNull);

      await tester.tap(find.byKey(const Key('issue-missing_item')));
      await tester.enterText(find.byKey(const Key('issue-description')), 'Faltou a bebida');
      await tester.pump();
      await tester.tap(find.byKey(const Key('issue-send')));
      await tester.pumpAndSettle();

      expect(repo.issuesOpened.single, (orderId: 9, category: IssueCategory.missingItem, description: 'Faltou a bebida'));
      expect(find.text('Recebemos o seu pedido de ajuda.'), findsOneWidget);
      expect(find.text('Recebido'), findsOneWidget);
    });

    testWidgets('shows what the team answered', (tester) async {
      final repo = FakeOrderRepository()
        ..orders = [testOrder(status: 'completed')]
        ..issuesToReturn = const [
          OrderIssue(
            id: 1,
            category: 'missing_item',
            description: 'Faltou a bebida',
            status: 'resolved',
            resolution: 'Reembolsámos a bebida.',
          ),
        ];
      await pumpOrder(tester, repo);

      expect(find.text('Resolvido'), findsOneWidget);
      expect(find.textContaining('Reembolsámos a bebida.'), findsOneWidget);
    });

    testWidgets('an order the customer can still cancel has no help button yet', (tester) async {
      await pumpOrder(tester, FakeOrderRepository()..orders = [testOrder()]);

      expect(find.byKey(const Key('order-help')), findsNothing);
      expect(find.byKey(const Key('cancel-order')), findsOneWidget);
    });
  });
}
