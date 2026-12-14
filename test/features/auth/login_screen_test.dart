import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/features/auth/presentation/login_screen.dart';

import '../../support/session_fakes.dart';

Future<FakeSession> pumpLogin(WidgetTester tester, {ApiException? error}) async {
  final fake = FakeSession(const SignedOut(), error: error);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sessionControllerProvider.overrideWith(() => fake)],
      child: const MaterialApp(home: LoginScreen()),
    ),
  );
  return fake;
}

void main() {
  testWidgets('empty fields show validation messages and call nothing', (
    tester,
  ) async {
    final fake = await pumpLogin(tester);

    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();

    expect(find.text('Indique o número de telefone.'), findsOneWidget);
    expect(find.text('Indique a palavra-passe.'), findsOneWidget);
    expect(fake.calls, isEmpty);
  });

  testWidgets('a malformed phone is rejected before calling the server', (
    tester,
  ) async {
    final fake = await pumpLogin(tester);

    await tester.enterText(find.byKey(const Key('login-phone')), '123');
    await tester.enterText(find.byKey(const Key('login-password')), 'segredo1');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();

    expect(find.textContaining('Número inválido'), findsOneWidget);
    expect(fake.calls, isEmpty);
  });

  testWidgets('valid data signs in with the typed values', (tester) async {
    final fake = await pumpLogin(tester);

    await tester.enterText(find.byKey(const Key('login-phone')), '84 123 4567');
    await tester.enterText(
      find.byKey(const Key('login-password')),
      'segredo123',
    );
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();

    expect(fake.calls.single, {
      'action': 'login',
      'phone': '84 123 4567',
      'password': 'segredo123',
    });
  });

  testWidgets('a server error is shown in plain Portuguese', (tester) async {
    await pumpLogin(
      tester,
      error: const ApiException(
        code: 'invalid_credentials',
        message: 'Telefone ou palavra-passe incorrectos.',
        statusCode: 401,
      ),
    );

    await tester.enterText(find.byKey(const Key('login-phone')), '841234567');
    await tester.enterText(find.byKey(const Key('login-password')), 'errada');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();

    expect(
      find.text('Telefone ou palavra-passe incorrectos.'),
      findsOneWidget,
    );
    // The button works again after the failure.
    expect(
      tester.widget<FilledButton>(find.byKey(const Key('login-submit'))).onPressed,
      isNotNull,
    );
  });

  testWidgets('the password is hidden until the eye is tapped', (tester) async {
    await pumpLogin(tester);

    EditableText field() => tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const Key('login-password')),
        matching: find.byType(EditableText),
      ),
    );

    expect(field().obscureText, true);

    await tester.tap(find.byIcon(Icons.visibility));
    await tester.pump();

    expect(field().obscureText, false);
  });
}
