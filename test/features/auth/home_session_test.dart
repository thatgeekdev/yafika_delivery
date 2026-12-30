import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/app.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/features/catalog/data/catalog_repository.dart';
import 'package:yafika_delivery/features/order/data/order_repository.dart';

import '../../support/catalog_fakes.dart';
import '../../support/order_fakes.dart';
import '../../support/screen.dart';
import '../../support/session_fakes.dart';

void main() {
  Future<FakeSession> pumpApp(
    WidgetTester tester,
    SessionState initial, {
    AppFlavor flavor = AppFlavor.cliente,
  }) async {
    final fake = FakeSession(initial);
    useTallScreen(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appFlavorProvider.overrideWithValue(flavor),
          sessionControllerProvider.overrideWith(() => fake),
          catalogRepositoryProvider.overrideWithValue(FakeCatalogRepository()),
          orderRepositoryProvider.overrideWithValue(FakeOrderRepository()),
        ],
        child: const YafikaApp(),
      ),
    );
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('the courier app asks signed out users to log in', (tester) async {
    await pumpApp(tester, const SignedOut(), flavor: AppFlavor.entregador);

    expect(find.byKey(const Key('login-submit')), findsOneWidget);
    expect(find.byKey(const Key('home-greeting')), findsNothing);
  });

  testWidgets('the customer app lets a visitor browse the stores', (tester) async {
    await pumpApp(tester, const SignedOut());

    expect(find.text('Pizzaria Beira'), findsOneWidget);
    expect(find.byKey(const Key('login-submit')), findsNothing);
  });

  testWidgets('a signed in customer lands on the stores and is greeted in the account tab', (
    tester,
  ) async {
    await pumpApp(tester, const SignedIn(testUser));

    expect(find.text('Pizzaria Beira'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tab-account')));
    await tester.pumpAndSettle();

    expect(find.text('Olá, Maria!'), findsOneWidget);
  });

  testWidgets('signing out leaves the account tab inviting the visitor to log in', (tester) async {
    final fake = await pumpApp(tester, const SignedIn(testUser));

    await tester.tap(find.byKey(const Key('tab-account')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-logout')));
    await tester.pumpAndSettle();

    expect(fake.calls.single['action'], 'logout');
    expect(find.byKey(const Key('home-greeting')), findsNothing);
    expect(find.byKey(const Key('sign-in-prompt-login')), findsOneWidget);
  });

  testWidgets('logging in from the visitor invitation takes the user back to the stores', (
    tester,
  ) async {
    await pumpApp(tester, const SignedOut());

    await tester.tap(find.byKey(const Key('open-login')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('login-phone')), '841234567');
    await tester.enterText(find.byKey(const Key('login-password')), 'segredo123');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login-submit')), findsNothing);
    expect(find.text('Pizzaria Beira'), findsOneWidget);
  });

  testWidgets('"Criar conta" opens the register screen', (tester) async {
    await pumpApp(tester, const SignedOut(), flavor: AppFlavor.entregador);

    await tester.tap(find.text('Criar conta'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('register-name')), findsOneWidget);
  });
}
