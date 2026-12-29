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
import 'package:yafika_delivery/features/courier/presentation/courier_providers.dart';
import 'package:yafika_delivery/features/order/data/order_models.dart';
import 'package:yafika_delivery/features/order/data/order_repository.dart';

import '../../support/address_fakes.dart';
import '../../support/catalog_fakes.dart';
import '../../support/courier_fakes.dart';
import '../../support/fake_http_adapter.dart';
import '../../support/order_fakes.dart';
import '../../support/session_fakes.dart';
import '../../support/screen.dart';

const activeJson = {
  'id': 31,
  'status': 'picked_up',
  'courier': {
    'name': 'João Macuácua',
    'phone': '+258851112233',
    'vehicle': 'mota',
    'plate': 'ABC 123 MC',
    'position': {'latitude': -19.84, 'longitude': 34.85, 'located_at': '2026-12-15T12:00:00+00:00'},
  },
  'code': '4821',
  'picked_up_at': '2026-12-15T11:50:00+00:00',
  'delivered_at': null,
  'failure_reason': null,
};

Future<({FakeMapLauncher map, FakePhoneLauncher phone})> pumpDetail(
  WidgetTester tester,
  FakeOrderRepository repo,
) async {
  final map = FakeMapLauncher();
  final phone = FakePhoneLauncher();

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
        mapLauncherProvider.overrideWithValue(map),
        phoneLauncherProvider.overrideWithValue(phone),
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

  return (map: map, phone: phone);
}

void main() {
  group('model', () {
    test('reads the courier, the position and the code', () {
      final d = OrderDelivery.fromJson(activeJson);

      expect(d.hasCourier, isTrue);
      expect(d.courierName, 'João Macuácua');
      expect(d.latitude, -19.84);
      expect(d.locatedAt, DateTime.utc(2026, 12, 15, 12));
      expect(d.code, '4821');
      expect(vehicleLabel(d.vehicle), 'Mota');
    });

    test('a finished delivery has no courier, position or code', () {
      final d = OrderDelivery.fromJson({
        'id': 31,
        'status': 'delivered',
        'courier': null,
        'code': null,
        'delivered_at': '2026-12-15T12:30:00+00:00',
      });

      expect(d.hasCourier, isFalse);
      expect(d.hasPosition, isFalse);
      expect(d.code, isNull);
      expect(d.isFinished, isTrue);
    });
  });

  group('repository', () {
    OrderRepository repo(FakeHttpAdapter adapter) => OrderRepository(
      ApiClient(createDio(baseUrl: 'http://api.test/api/v1', adapter: adapter)),
    );

    test('reads the delivery of an order', () async {
      final adapter = FakeHttpAdapter((_) async => jsonResponse({'data': activeJson}, 200));

      final d = await repo(adapter).delivery(9);

      expect(adapter.requests.single.path, '/orders/9/delivery');
      expect(d?.courierName, 'João Macuácua');
    });

    test('an order with no delivery yet is not an error', () async {
      final adapter = FakeHttpAdapter(
        (_) async => jsonResponse({
          'error': {'code': 'delivery_not_found', 'message': 'Este pedido ainda não tem entrega.'},
        }, 404),
      );

      expect(await repo(adapter).delivery(9), isNull);
    });
  });

  group('order screen', () {
    testWidgets('shows the courier, the vehicle and the code to tell at the door', (tester) async {
      final repo = FakeOrderRepository()
        ..orders = [testOrder(status: 'ready_for_pickup')]
        ..deliveryToReturn = OrderDelivery.fromJson(activeJson);
      await pumpDetail(tester, repo);

      expect(find.byKey(const Key('delivery-section')), findsOneWidget);
      expect(find.text('João Macuácua'), findsOneWidget);
      expect(find.text('Mota · ABC 123 MC'), findsOneWidget);
      expect(find.byKey(const Key('delivery-code-value')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('delivery-code-value'))).data,
        '4821',
      );
    });

    testWidgets('calls the courier and opens the last position', (tester) async {
      final repo = FakeOrderRepository()
        ..orders = [testOrder(status: 'ready_for_pickup')]
        ..deliveryToReturn = OrderDelivery.fromJson(activeJson);
      final h = await pumpDetail(tester, repo);

      await tester.tap(find.byKey(const Key('courier-call')));
      await tester.tap(find.byKey(const Key('courier-map')));
      await tester.pump();

      expect(h.phone.called, ['+258851112233']);
      expect(h.map.opened, [(lat: -19.84, lng: 34.85)]);
    });

    testWidgets('without a position there is no map button', (tester) async {
      final json = {
        ...activeJson,
        'courier': {...(activeJson['courier'] as Map<String, Object?>), 'position': null},
      };
      final repo = FakeOrderRepository()
        ..orders = [testOrder(status: 'ready_for_pickup')]
        ..deliveryToReturn = OrderDelivery.fromJson(json);
      await pumpDetail(tester, repo);

      expect(find.byKey(const Key('courier-map')), findsNothing);
      expect(find.byKey(const Key('courier-call')), findsOneWidget);
    });

    testWidgets('after delivery the contact and the code are gone', (tester) async {
      final repo = FakeOrderRepository()
        ..orders = [testOrder(status: 'completed')]
        ..deliveryToReturn = OrderDelivery.fromJson({
          'id': 31,
          'status': 'delivered',
          'courier': null,
          'code': null,
        });
      await pumpDetail(tester, repo);

      expect(find.byKey(const Key('delivery-section')), findsNothing);
      expect(find.byKey(const Key('delivery-code-value')), findsNothing);
    });

    testWidgets('an order with no delivery yet shows no courier area', (tester) async {
      final repo = FakeOrderRepository()..orders = [testOrder()];
      await pumpDetail(tester, repo);

      expect(find.byKey(const Key('delivery-section')), findsNothing);
    });
  });
}
