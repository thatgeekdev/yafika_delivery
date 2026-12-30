import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/app.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/features/cart/data/cart_store.dart';
import 'package:yafika_delivery/features/catalog/data/catalog_repository.dart';

import '../../support/catalog_fakes.dart';
import '../../support/session_fakes.dart';
import '../../support/screen.dart';

Future<FakeCatalogRepository> pumpApp(
  WidgetTester tester, {
  FakeCatalogRepository? repository,
  SessionState session = const SignedOut(),
}) async {
  final repo = repository ?? FakeCatalogRepository();
  useTallScreen(tester);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appFlavorProvider.overrideWithValue(AppFlavor.cliente),
        sessionControllerProvider.overrideWith(() => FakeSession(session)),
        catalogRepositoryProvider.overrideWithValue(repo),
        cartStoreProvider.overrideWithValue(InMemoryCartStore()),
      ],
      child: const YafikaApp(),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  testWidgets('a visitor without account sees the stores', (tester) async {
    await pumpApp(tester);

    expect(find.text('Pizzaria Beira'), findsOneWidget);
    expect(find.text('Padaria Central'), findsOneWidget);
    expect(find.text('Aberta'), findsOneWidget);
    expect(find.text('Fechada'), findsOneWidget);
    expect(find.byKey(const Key('open-login')), findsOneWidget);
  });

  testWidgets('"Abertas agora" asks the server only for open stores', (
    tester,
  ) async {
    final repo = await pumpApp(tester);

    await tester.tap(find.byKey(const Key('filter-open')));
    await tester.pumpAndSettle();

    expect(repo.storeCalls.last.openNow, true);
    expect(find.text('Pizzaria Beira'), findsOneWidget);
    expect(find.text('Padaria Central'), findsNothing);
  });

  testWidgets('the "Abertas agora" chip swaps its icon instead of showing two', (
    tester,
  ) async {
    await pumpApp(tester);
    Finder icon(IconData data) => find.descendant(
      of: find.byKey(const Key('filter-open')),
      matching: find.byIcon(data),
    );

    expect(icon(Icons.schedule_rounded), findsOneWidget);
    expect(icon(Icons.check_circle_rounded), findsNothing);

    await tester.tap(find.byKey(const Key('filter-open')));
    await tester.pumpAndSettle();

    expect(icon(Icons.check_circle_rounded), findsOneWidget);
    expect(icon(Icons.schedule_rounded), findsNothing);
    expect(icon(Icons.check), findsNothing);

    await tester.tap(find.byKey(const Key('filter-open')));
    await tester.pumpAndSettle();

    expect(icon(Icons.schedule_rounded), findsOneWidget);
    expect(icon(Icons.check_circle_rounded), findsNothing);
  });

  testWidgets('searching waits for a pause in typing', (tester) async {
    final repo = await pumpApp(tester);
    final before = repo.storeCalls.length;

    await tester.enterText(find.byKey(const Key('store-search')), 'pad');
    await tester.pump(const Duration(milliseconds: 100));
    expect(repo.storeCalls.length, before);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(repo.storeCalls.last.query, 'pad');
    expect(find.text('Padaria Central'), findsOneWidget);
    expect(find.text('Pizzaria Beira'), findsNothing);
  });

  testWidgets('no match shows an empty message', (tester) async {
    await pumpApp(tester);

    await tester.enterText(find.byKey(const Key('store-search')), 'zzz');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('Nenhuma loja encontrada.'), findsOneWidget);
  });

  testWidgets('a connection failure shows a retry that recovers', (
    tester,
  ) async {
    final repo = FakeCatalogRepository(
      error: const ApiException(
        code: ApiException.networkError,
        message: 'Sem ligação ao servidor. Verifique a internet.',
      ),
    );
    await pumpApp(tester, repository: repo);

    expect(find.text('Sem ligação ao servidor. Verifique a internet.'), findsOneWidget);

    repo.error = null;
    await tester.tap(find.byKey(const Key('retry')));
    await tester.pumpAndSettle();

    expect(find.text('Pizzaria Beira'), findsOneWidget);
  });

  testWidgets('opening a store shows its menu with prices', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('store-1')));
    await tester.pumpAndSettle();

    expect(find.text('Pizzas'), findsWidgets);
    expect(find.text('Pizza Margherita'), findsOneWidget);
    expect(find.text('350,00 MT'), findsOneWidget);
    expect(find.text('Esgotado'), findsOneWidget);
    expect(find.byKey(const Key('store-closed-banner')), findsNothing);
  });

  testWidgets('a closed store says so but still shows the menu', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('store-2')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('store-closed-banner')), findsOneWidget);
  });

  testWidgets('product detail: required option, price follows the choice', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('store-1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('product-100')));
    await tester.pumpAndSettle();

    String total() =>
        tester.widget<Text>(find.byKey(const Key('indicative-total'))).data!;

    expect(find.text('Obrigatório'), findsOneWidget);
    expect(total(), '350,00 MT');

    await tester.tap(find.byKey(const Key('option-11'))); // Grande +100,00
    await tester.pump();
    expect(total(), '450,00 MT');

    await tester.tap(find.byKey(const Key('qty-plus')));
    await tester.pump();
    expect(total(), '900,00 MT');
    expect(find.textContaining('Preço indicativo'), findsOneWidget);
  });

  testWidgets('an unavailable product cannot be opened', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('store-1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('product-101')), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('indicative-total')), findsNothing);
  });
}
