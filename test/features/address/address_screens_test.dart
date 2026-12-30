import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/app.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/core/location/location_service.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/features/address/data/address_repository.dart';
import 'package:yafika_delivery/features/cart/data/cart_store.dart';
import 'package:yafika_delivery/features/catalog/data/catalog_repository.dart';
import 'package:yafika_delivery/features/order/data/order_repository.dart';

import '../../support/address_fakes.dart';
import '../../support/catalog_fakes.dart';
import '../../support/order_fakes.dart';
import '../../support/session_fakes.dart';
import '../../support/screen.dart';

Future<void> pumpApp(
  WidgetTester tester, {
  required FakeAddressRepository addresses,
  FakeLocationService? location,
}) async {
  useTallScreen(tester);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appFlavorProvider.overrideWithValue(AppFlavor.cliente),
        sessionControllerProvider.overrideWith(() => FakeSession(const SignedIn(testUser))),
        catalogRepositoryProvider.overrideWithValue(FakeCatalogRepository()),
        orderRepositoryProvider.overrideWithValue(FakeOrderRepository()),
        cartStoreProvider.overrideWithValue(InMemoryCartStore()),
        addressRepositoryProvider.overrideWithValue(addresses),
        locationServiceProvider.overrideWithValue(location ?? FakeLocationService()),
      ],
      child: const YafikaApp(),
    ),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(const Key('open-account')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('home-addresses')));
  await tester.pumpAndSettle();
}

Future<void> fillForm(WidgetTester tester, {String reference = 'Portão azul'}) async {
  await tester.enterText(find.byKey(const Key('address-neighborhood')), 'Macuti');
  await tester.enterText(find.byKey(const Key('address-reference')), reference);
}

void main() {
  testWidgets('lists the saved addresses, the default marked', (tester) async {
    await pumpApp(tester, addresses: FakeAddressRepository());

    expect(find.text('Casa · predefinida'), findsOneWidget);
    expect(find.text('Trabalho'), findsOneWidget);
    expect(find.textContaining('Ponta Gea'), findsOneWidget);
  });

  testWidgets('an empty list invites the customer to add one', (tester) async {
    await pumpApp(tester, addresses: FakeAddressRepository(const []));

    expect(find.text('Ainda não guardou nenhuma morada.'), findsOneWidget);
  });

  testWidgets('the reference point is mandatory', (tester) async {
    final repo = FakeAddressRepository(const []);
    await pumpApp(tester, addresses: repo);
    await tester.tap(find.byKey(const Key('add-address')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('address-neighborhood')), 'Macuti');
    await tester.tap(find.byKey(const Key('use-location')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('address-save')));
    await tester.tap(find.byKey(const Key('address-save')));
    await tester.pump();

    expect(find.textContaining('ponto de referência'), findsWidgets);
    expect(repo.created, isEmpty);
  });

  testWidgets('saving needs the location to be marked first', (tester) async {
    final repo = FakeAddressRepository(const []);
    await pumpApp(tester, addresses: repo);
    await tester.tap(find.byKey(const Key('add-address')));
    await tester.pumpAndSettle();

    await fillForm(tester);
    await tester.ensureVisible(find.byKey(const Key('address-save')));
    await tester.tap(find.byKey(const Key('address-save')));
    await tester.pump();

    expect(find.textContaining('Usar a minha localização'), findsWidgets);
    expect(repo.created, isEmpty);
  });

  testWidgets('a complete address is saved with the phone position and shows in the list', (
    tester,
  ) async {
    final repo = FakeAddressRepository(const []);
    await pumpApp(tester, addresses: repo);
    await tester.tap(find.byKey(const Key('add-address')));
    await tester.pumpAndSettle();

    await fillForm(tester);
    await tester.tap(find.byKey(const Key('use-location')));
    await tester.pumpAndSettle();
    expect(find.text('Localização marcada'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('address-save')));
    await tester.tap(find.byKey(const Key('address-save')));
    await tester.pumpAndSettle();

    expect(repo.created.single.latitude, -19.84);
    expect(repo.created.single.referencePoint, 'Portão azul');
    expect(find.text('Casa · predefinida'), findsOneWidget);
  });

  testWidgets('location refused explains why and does not mark a point', (
    tester,
  ) async {
    await pumpApp(
      tester,
      addresses: FakeAddressRepository(const []),
      location: FakeLocationService(
        error: const LocationException('A localização está desligada.'),
      ),
    );
    await tester.tap(find.byKey(const Key('add-address')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('use-location')));
    await tester.pumpAndSettle();

    expect(find.text('A localização está desligada.'), findsOneWidget);
    expect(find.text('Usar a minha localização'), findsOneWidget);
  });

  testWidgets('a server rejection (outside Mozambique) is shown', (tester) async {
    final repo = FakeAddressRepository(const [])
      ..createError = const ApiException(
        code: 'validation_failed',
        message: 'O ponto tem de estar em Moçambique.',
        statusCode: 422,
      );
    await pumpApp(tester, addresses: repo);
    await tester.tap(find.byKey(const Key('add-address')));
    await tester.pumpAndSettle();

    await fillForm(tester);
    await tester.tap(find.byKey(const Key('use-location')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('address-save')));
    await tester.tap(find.byKey(const Key('address-save')));
    await tester.pumpAndSettle();

    expect(find.text('O ponto tem de estar em Moçambique.'), findsOneWidget);
  });

  testWidgets('deleting an address removes it from the list', (tester) async {
    final repo = FakeAddressRepository();
    await pumpApp(tester, addresses: repo);

    await tester.tap(find.byKey(const Key('address-menu-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apagar'));
    await tester.pumpAndSettle();

    expect(repo.deleted, [2]);
    expect(find.text('Trabalho'), findsNothing);
  });

  testWidgets('making another address the default moves the mark', (tester) async {
    await pumpApp(tester, addresses: FakeAddressRepository());

    await tester.tap(find.byKey(const Key('address-menu-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tornar predefinida'));
    await tester.pumpAndSettle();

    expect(find.text('Trabalho · predefinida'), findsOneWidget);
    expect(find.text('Casa'), findsOneWidget);
  });
}
