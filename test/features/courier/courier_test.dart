import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/app.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/core/format/money.dart';
import 'package:yafika_delivery/core/location/location_service.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/features/courier/data/courier_models.dart';
import 'package:yafika_delivery/features/courier/data/courier_repository.dart';
import 'package:yafika_delivery/features/courier/presentation/courier_providers.dart';

import '../../support/courier_fakes.dart';
import '../../support/session_fakes.dart';

class Harness {
  Harness(this.repo);

  final FakeCourierRepository repo;
  final map = FakeMapLauncher();
  final phone = FakePhoneLauncher();
}

Future<Harness> pumpCourier(WidgetTester tester, FakeCourierRepository repo) async {
  final h = Harness(repo);

  // Tall enough that the bottom bar never hides what the tests tap.
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appFlavorProvider.overrideWithValue(AppFlavor.entregador),
        sessionControllerProvider.overrideWith(() => FakeSession(const SignedIn(courierUser))),
        courierRepositoryProvider.overrideWithValue(repo),
        locationServiceProvider.overrideWithValue(FakeLocation()),
        mapLauncherProvider.overrideWithValue(h.map),
        phoneLauncherProvider.overrideWithValue(h.phone),
      ],
      child: const YafikaApp(),
    ),
  );
  await tester.pumpAndSettle();

  return h;
}

void main() {
  group('models', () {
    test('an offer counts down and never goes below zero', () {
      final offer = testOffer(expiresAt: DateTime.utc(2026, 12, 15, 12, 0, 30));

      expect(offer.secondsLeft(DateTime.utc(2026, 12, 15, 12)), 30);
      expect(offer.secondsLeft(DateTime.utc(2026, 12, 15, 12, 5)), 0);
    });

    test('an active delivery reads decimal-string coordinates and a hidden customer', () {
      final delivery = ActiveDelivery.fromJson({
        'id': 1,
        'status': 'delivered',
        'order': {'number': 'YF-1', 'ready': false},
        'store': {'name': 'Loja', 'address': 'Rua', 'latitude': '-19.830000', 'longitude': '34.840000'},
        'destination': {'neighborhood': 'Macuti', 'reference_point': 'Portão', 'instructions': null},
        'customer': null,
        'courier_amount_minor': 8000,
        'collect_cash_minor': 0,
        'currency': 'MZN',
      });

      expect(delivery.storeLatitude, -19.83);
      expect(delivery.customerPhone, isNull);
      expect(delivery.destinationLatitude, isNull);
    });

    test('cash is over the limit only when a limit exists', () {
      expect(const CashInfo(heldMinor: 500, limitMinor: null).overLimit, isFalse);
      expect(const CashInfo(heldMinor: 500, limitMinor: 500).overLimit, isTrue);
      expect(const CashInfo(heldMinor: 499, limitMinor: 500).overLimit, isFalse);
    });
  });

  group('home', () {
    testWidgets('starts offline and goes online with the switch, sending the position', (tester) async {
      final repo = FakeCourierRepository();
      await pumpCourier(tester, repo);

      expect(find.text('Está offline'), findsOneWidget);

      await tester.tap(find.byKey(const Key('courier-online')));
      await tester.pumpAndSettle();

      expect(repo.calls, ['online:true']);
      expect(find.text('Está online'), findsOneWidget);
      expect(repo.locations, [(lat: -19.84, lng: 34.85)]);
    });

    testWidgets('shows the server message when going offline is refused', (tester) async {
      final repo = FakeCourierRepository(online: true);
      await pumpCourier(tester, repo);
      repo.error = const ApiException(
        code: 'delivery_in_progress',
        message: 'Termine a entrega em curso antes de ficar offline.',
        statusCode: 409,
      );

      await tester.tap(find.byKey(const Key('courier-online')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('courier-message')), findsOneWidget);
      expect(find.text('Termine a entrega em curso antes de ficar offline.'), findsOneWidget);
    });

    testWidgets('shows an offer with the earning and the cash to collect', (tester) async {
      await pumpCourier(tester, FakeCourierRepository(online: true, offers: [testOffer()]));

      expect(find.text('Pizzaria Beira'), findsOneWidget);
      expect(find.text('Entregar em: Macuti'), findsOneWidget);
      expect(find.text('Ganha ${formatMoney(8000)}'), findsOneWidget);
      expect(find.text('Cobrar ao cliente: ${formatMoney(105782)}'), findsOneWidget);
      expect(find.byKey(const Key('offer-countdown')), findsOneWidget);
    });

    testWidgets('does not ask to collect cash on an electronic order', (tester) async {
      await pumpCourier(
        tester,
        FakeCourierRepository(online: true, offers: [testOffer(paymentMethod: 'mpesa')]),
      );

      expect(find.byKey(const Key('offer-cash')), findsNothing);
    });

    testWidgets('an expired offer cannot be answered', (tester) async {
      final repo = FakeCourierRepository(
        online: true,
        offers: [testOffer(expiresAt: DateTime.utc(2020))],
      );
      await pumpCourier(tester, repo);

      expect(find.text('Expirou'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byKey(const Key('offer-accept'))).onPressed, isNull);
      expect(tester.widget<OutlinedButton>(find.byKey(const Key('offer-decline'))).onPressed, isNull);
    });

    testWidgets('declining removes the offer', (tester) async {
      final repo = FakeCourierRepository(online: true, offers: [testOffer()]);
      await pumpCourier(tester, repo);

      await tester.tap(find.byKey(const Key('offer-decline')));
      await tester.pumpAndSettle();

      expect(repo.calls, ['decline:5']);
      expect(find.text('Pizzaria Beira'), findsNothing);
    });

    testWidgets('accepting opens the delivery in progress', (tester) async {
      final repo = FakeCourierRepository(online: true, offers: [testOffer()]);
      await pumpCourier(tester, repo);

      await tester.tap(find.byKey(const Key('offer-accept')));
      await tester.pumpAndSettle();

      expect(repo.calls, ['accept:5']);
      expect(find.text('Entrega em curso'), findsOneWidget);
      expect(find.byKey(const Key('delivery-arrived-store')), findsOneWidget);
    });

    testWidgets('an offer that is gone shows the server message and refreshes', (tester) async {
      final repo = FakeCourierRepository(online: true, offers: [testOffer()]);
      await pumpCourier(tester, repo);
      repo.error = const ApiException(
        code: 'offer_expired',
        message: 'A oferta expirou.',
        statusCode: 409,
      );

      await tester.tap(find.byKey(const Key('offer-accept')));
      await tester.pumpAndSettle();

      expect(find.text('A oferta expirou.'), findsOneWidget);
    });

    testWidgets('warns about the cash the courier holds', (tester) async {
      await pumpCourier(
        tester,
        FakeCourierRepository(
          online: true,
          cashInfo: const CashInfo(heldMinor: 250000, limitMinor: 200000),
        ),
      );

      expect(find.byKey(const Key('courier-cash')), findsOneWidget);
      expect(find.text('Numerário consigo: ${formatMoney(250000)}'), findsOneWidget);
      expect(find.textContaining('Entregue o dinheiro à Yafika'), findsOneWidget);
    });

    testWidgets('links to the delivery in progress', (tester) async {
      await pumpCourier(
        tester,
        FakeCourierRepository(online: true, active: testDelivery(status: DeliveryStep.pickedUp)),
      );

      expect(find.text('A caminho do cliente'), findsOneWidget);

      await tester.tap(find.byKey(const Key('courier-active')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('delivery-arrived-destination')), findsOneWidget);
    });
  });

  group('delivery in progress', () {
    testWidgets('walks the steps, waiting for the store to mark the order ready', (tester) async {
      final repo = FakeCourierRepository(online: true, active: testDelivery());
      await pumpCourier(tester, repo);
      await tester.tap(find.byKey(const Key('courier-active')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('delivery-arrived-store')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('delivery-not-ready')), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byKey(const Key('delivery-picked-up'))).onPressed,
        isNull,
      );

      repo.active = testDelivery(status: DeliveryStep.atStore, ready: true);
      await tester.drag(find.byType(ListView), const Offset(0, 400));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('delivery-picked-up')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('delivery-arrived-destination')));
      await tester.pumpAndSettle();

      expect(repo.calls, ['arrived-store:31', 'picked-up:31', 'arrived-destination:31']);
      expect(find.byKey(const Key('delivery-code')), findsOneWidget);
    });

    testWidgets('shows the customer contact and opens navigation and the phone', (tester) async {
      final repo = FakeCourierRepository(online: true, active: testDelivery());
      final h = await pumpCourier(tester, repo);
      await tester.tap(find.byKey(const Key('courier-active')));
      await tester.pumpAndSettle();

      expect(find.text('Maria Joaquina'), findsOneWidget);
      expect(find.text('Ponto de referência: Portão azul'), findsOneWidget);
      expect(find.byKey(const Key('delivery-cash')), findsOneWidget);

      await tester.tap(find.byKey(const Key('store-navigate')));
      await tester.tap(find.byKey(const Key('customer-call')));
      await tester.pump();

      expect(h.map.opened, [(lat: -19.83, lng: 34.84)]);
      expect(h.phone.called, ['+258841234567']);
    });

    testWidgets('does not ask to collect cash when already paid', (tester) async {
      final repo = FakeCourierRepository(
        online: true,
        active: testDelivery(collectCashMinor: 0),
      );
      await pumpCourier(tester, repo);
      await tester.tap(find.byKey(const Key('courier-active')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('delivery-cash')), findsNothing);
      expect(find.text('Já pago. Não cobre nada ao cliente.'), findsOneWidget);
    });

    Future<FakeCourierRepository> atDestination(WidgetTester tester) async {
      final repo = FakeCourierRepository(
        online: true,
        active: testDelivery(status: DeliveryStep.atDestination),
      );
      await pumpCourier(tester, repo);
      await tester.tap(find.byKey(const Key('courier-active')));
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets('refuses a code that is not 4 digits without calling the server', (tester) async {
      final repo = await atDestination(tester);

      await tester.enterText(find.byKey(const Key('delivery-code')), '12');
      await tester.tap(find.byKey(const Key('delivery-complete')));
      await tester.pumpAndSettle();

      expect(find.text('O código tem 4 dígitos. Peça-o ao cliente.'), findsOneWidget);
      expect(repo.calls, isEmpty);
    });

    testWidgets('a wrong code shows the server message and the attempts left', (tester) async {
      final repo = await atDestination(tester);
      repo.error = const ApiException(
        code: 'code_invalid',
        message: 'Código errado. Peça o código ao cliente.',
        statusCode: 422,
        details: {'attempts_left': 4},
      );

      await tester.enterText(find.byKey(const Key('delivery-code')), '0000');
      await tester.tap(find.byKey(const Key('delivery-complete')));
      await tester.pumpAndSettle();

      expect(
        find.text('Código errado. Peça o código ao cliente. Restam 4 tentativas.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('delivery-complete')), findsOneWidget);
    });

    testWidgets('the right code finishes the delivery and returns home', (tester) async {
      final repo = await atDestination(tester);

      await tester.enterText(find.byKey(const Key('delivery-code')), '4821');
      await tester.tap(find.byKey(const Key('delivery-complete')));
      await tester.pumpAndSettle();

      expect(repo.calls, ['complete:31:4821']);
      expect(find.text('Entrega concluída. Bom trabalho!'), findsOneWidget);
      expect(find.text('Yafika Entregador'), findsOneWidget);
    });

    testWidgets('a failed delivery needs a reason, and a note for "other"', (tester) async {
      final repo = await atDestination(tester);

      await tester.tap(find.byKey(const Key('delivery-fail')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('fail-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Escolha o motivo.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('fail-other')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('fail-submit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('fail-error')), findsOneWidget);
      expect(repo.calls, isEmpty);

      await tester.tap(find.byKey(const Key('fail-customer_absent')));
      await tester.enterText(find.byKey(const Key('fail-note')), 'Ninguém atendeu.');
      await tester.tap(find.byKey(const Key('fail-submit')));
      await tester.pumpAndSettle();

      expect(repo.calls, ['fail:31:customer_absent:Ninguém atendeu.']);
      expect(find.text('Registado. A Yafika vai tratar do pedido.'), findsOneWidget);
    });
  });

  group('earnings', () {
    testWidgets('shows today, the week and each day', (tester) async {
      final repo = FakeCourierRepository(
        online: true,
        earningsData: const Earnings(
          currency: 'MZN',
          todayMinor: 15000,
          weekMinor: 21000,
          days: [
            EarningsDay(date: '2026-12-16', deliveries: 2, amountMinor: 15000),
            EarningsDay(date: '2026-12-15', deliveries: 1, amountMinor: 6000),
          ],
        ),
      );
      await pumpCourier(tester, repo);

      await tester.tap(find.byKey(const Key('courier-earnings')));
      await tester.pumpAndSettle();

      expect(find.text(formatMoney(15000)), findsNWidgets(2)); // total de hoje e linha do dia
      expect(find.text(formatMoney(21000)), findsOneWidget);
      expect(find.text('16/12/2026'), findsOneWidget);
      expect(find.text('2 entregas'), findsOneWidget);
      expect(find.text('1 entrega'), findsOneWidget);
    });
  });
}
