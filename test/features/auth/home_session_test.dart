import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/app.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';

import '../../support/session_fakes.dart';

void main() {
  Future<FakeSession> pumpApp(WidgetTester tester, SessionState initial) async {
    final fake = FakeSession(initial);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appFlavorProvider.overrideWithValue(AppFlavor.entregador),
          sessionControllerProvider.overrideWith(() => fake),
        ],
        child: const YafikaApp(),
      ),
    );
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('signed out users land on the login screen', (tester) async {
    await pumpApp(tester, const SignedOut());

    expect(find.byKey(const Key('login-submit')), findsOneWidget);
    expect(find.byKey(const Key('home-greeting')), findsNothing);
  });

  testWidgets('signed in users land on home, greeted by first name', (
    tester,
  ) async {
    await pumpApp(tester, const SignedIn(testUser));

    expect(find.text('Olá, Maria!'), findsOneWidget);
    expect(find.byKey(const Key('login-submit')), findsNothing);
  });

  testWidgets('signing out sends the user back to login', (tester) async {
    final fake = await pumpApp(tester, const SignedIn(testUser));

    await tester.tap(find.byKey(const Key('home-logout')));
    await tester.pumpAndSettle();

    expect(fake.calls.single['action'], 'logout');
    expect(find.byKey(const Key('login-submit')), findsOneWidget);
  });

  testWidgets('logging in takes the user to home without extra navigation', (
    tester,
  ) async {
    await pumpApp(tester, const SignedOut());

    await tester.enterText(find.byKey(const Key('login-phone')), '841234567');
    await tester.enterText(
      find.byKey(const Key('login-password')),
      'segredo123',
    );
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Olá, Maria!'), findsOneWidget);
  });

  testWidgets('"Criar conta" opens the register screen', (tester) async {
    await pumpApp(tester, const SignedOut());

    await tester.tap(find.text('Criar conta'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('register-name')), findsOneWidget);
  });
}
