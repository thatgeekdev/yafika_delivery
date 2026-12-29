import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/app.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/features/cart/data/cart_store.dart';
import 'package:yafika_delivery/features/cart/domain/cart.dart';
import 'package:yafika_delivery/features/catalog/data/catalog_repository.dart';

import '../../support/catalog_fakes.dart';
import '../../support/session_fakes.dart';
import '../../support/screen.dart';

Future<InMemoryCartStore> pumpApp(
  WidgetTester tester, {
  Cart saved = const Cart(),
}) async {
  final store = InMemoryCartStore(saved);
  useTallScreen(tester);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appFlavorProvider.overrideWithValue(AppFlavor.cliente),
        sessionControllerProvider.overrideWith(() => FakeSession(const SignedOut())),
        catalogRepositoryProvider.overrideWithValue(FakeCatalogRepository()),
        cartStoreProvider.overrideWithValue(store),
      ],
      child: const YafikaApp(),
    ),
  );
  await tester.pumpAndSettle();
  return store;
}

Future<void> openPizza(WidgetTester tester, {int storeKey = 1}) async {
  await tester.tap(find.byKey(Key('store-$storeKey')));
  await tester.pumpAndSettle();
}

Future<void> addPizza(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('product-100')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('option-10')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('add-to-cart')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('add is blocked until the required option is chosen', (tester) async {
    await pumpApp(tester);
    await openPizza(tester);

    await tester.tap(find.byKey(const Key('product-100')));
    await tester.pumpAndSettle();

    final button = tester.widget<FilledButton>(find.byKey(const Key('add-to-cart')));
    expect(button.onPressed, isNull);
    expect(find.text('Escolha: Tamanho'), findsOneWidget);
  });

  testWidgets('adding a product shows the cart bar and saves the cart', (tester) async {
    final store = await pumpApp(tester);
    await openPizza(tester);
    await addPizza(tester);

    expect(find.byKey(const Key('open-cart')), findsOneWidget);
    expect(find.text('Ver carrinho (1)'), findsOneWidget);
    expect(store.saved.itemCount, 1);
    expect(store.saved.storeId, 1);
  });

  testWidgets('the cart opens with the line, quantity and subtotal', (tester) async {
    await pumpApp(tester);
    await openPizza(tester);
    await addPizza(tester);

    await tester.tap(find.byKey(const Key('open-cart')));
    await tester.pumpAndSettle();

    expect(find.text('Pizza Margherita'), findsOneWidget);
    expect(find.text('Média'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('cart-subtotal'))).data,
      '350,00 MT',
    );

    await tester.tap(find.byKey(const Key('plus-100|10|')));
    await tester.pump();

    expect(
      tester.widget<Text>(find.byKey(const Key('cart-subtotal'))).data,
      '700,00 MT',
    );
  });

  testWidgets('removing the last line empties the cart', (tester) async {
    final store = await pumpApp(tester);
    await openPizza(tester);
    await addPizza(tester);
    await tester.tap(find.byKey(const Key('open-cart')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('remove-100|10|')));
    await tester.pumpAndSettle();

    expect(find.text('O carrinho está vazio.'), findsOneWidget);
    expect(store.saved.isEmpty, true);
  });

  testWidgets('the cart is still there after the app restarts', (tester) async {
    const saved = Cart(
      storeId: 1,
      storeName: 'Pizzaria Beira',
      lines: [
        CartLine(
          productId: 100,
          name: 'Pizza Margherita',
          currency: 'MZN',
          unitPriceMinor: 35000,
          quantity: 2,
          optionIds: [10],
          optionNames: ['Média'],
        ),
      ],
    );
    await pumpApp(tester, saved: saved);

    await openPizza(tester);

    expect(find.text('Ver carrinho (2)'), findsOneWidget);
  });

  testWidgets('adding from another store asks before replacing the cart', (tester) async {
    const other = Cart(
      storeId: 99,
      storeName: 'Outra Loja',
      lines: [
        CartLine(
          productId: 1,
          name: 'Pão',
          currency: 'MZN',
          unitPriceMinor: 500,
          quantity: 1,
        ),
      ],
    );
    final store = await pumpApp(tester, saved: other);
    await openPizza(tester);

    await tester.tap(find.byKey(const Key('product-100')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('option-10')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-to-cart')));
    await tester.pumpAndSettle();

    expect(find.text('Começar um novo carrinho?'), findsOneWidget);

    // Keeping the old cart changes nothing.
    await tester.tap(find.byKey(const Key('keep-cart')));
    await tester.pumpAndSettle();
    expect(store.saved.storeId, 99);

    // Replacing starts a new one with the pizza.
    await tester.tap(find.byKey(const Key('product-100')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('option-10')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('add-to-cart')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('replace-cart')));
    await tester.pumpAndSettle();

    expect(store.saved.storeId, 1);
    expect(store.saved.lines.single.productId, 100);
  });

  testWidgets('a closed store cannot be ordered from', (tester) async {
    await pumpApp(tester);
    await openPizza(tester, storeKey: 2);

    expect(find.byKey(const Key('store-closed-banner')), findsOneWidget);
    expect(find.byKey(const Key('open-cart')), findsNothing);
  });
}
