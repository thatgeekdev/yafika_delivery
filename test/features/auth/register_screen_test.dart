import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/features/auth/data/auth_repository.dart';
import 'package:yafika_delivery/features/auth/presentation/register_screen.dart';

import '../../support/session_fakes.dart';

class FakeAuthRepository implements AuthRepository {
  final List<(String, OtpPurpose)> otpRequests = [];
  ApiException? otpError;

  @override
  Future<OtpRequested> requestOtp(String phone, OtpPurpose purpose) async {
    otpRequests.add((phone, purpose));
    if (otpError != null) throw otpError!;
    return const OtpRequested(
      maskedPhone: '+258 84 *** 4567',
      expiresIn: 300,
      resendIn: 60,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeAuthRepository repository;
  late FakeSession session;

  Future<void> pumpRegister(WidgetTester tester, {ApiException? error}) async {
    repository = FakeAuthRepository();
    session = FakeSession(const SignedOut(), error: error);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(repository),
          sessionControllerProvider.overrideWith(() => session),
        ],
        child: const MaterialApp(home: RegisterScreen()),
      ),
    );
  }

  Future<void> fillFirstStep(WidgetTester tester) async {
    await tester.enterText(
      find.byKey(const Key('register-name')),
      'Maria Joaquina',
    );
    await tester.enterText(find.byKey(const Key('register-phone')), '841234567');
    await tester.tap(find.byKey(const Key('register-submit')));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('step one asks only for name and phone', (tester) async {
    await pumpRegister(tester);

    expect(find.byKey(const Key('register-code')), findsNothing);
    expect(find.byKey(const Key('register-password')), findsNothing);
    expect(find.text('Enviar código'), findsOneWidget);
  });

  testWidgets('sending the code reveals the code and password fields', (
    tester,
  ) async {
    await pumpRegister(tester);
    await fillFirstStep(tester);

    expect(repository.otpRequests.single, ('841234567', OtpPurpose.register));
    expect(find.byKey(const Key('register-code')), findsOneWidget);
    expect(find.byKey(const Key('register-password')), findsOneWidget);
    expect(find.textContaining('+258 84 *** 4567'), findsOneWidget);
    // Cooldown announced by the server.
    expect(find.text('Reenviar código em 60s'), findsOneWidget);
  });

  testWidgets('the resend button waits for the cooldown', (tester) async {
    await pumpRegister(tester);
    await fillFirstStep(tester);

    TextButton resend() =>
        tester.widget<TextButton>(find.byKey(const Key('resend-code')));
    expect(resend().onPressed, isNull);

    await tester.pump(const Duration(seconds: 60));

    expect(resend().onPressed, isNotNull);
    expect(find.text('Reenviar código'), findsOneWidget);
  });

  testWidgets('a weak password is rejected before registering', (tester) async {
    await pumpRegister(tester);
    await fillFirstStep(tester);

    await tester.enterText(find.byKey(const Key('register-code')), '123456');
    await tester.enterText(find.byKey(const Key('register-password')), 'curta');
    await tester.tap(find.byKey(const Key('register-submit')));
    await tester.pump();

    expect(find.text('Use pelo menos 8 caracteres.'), findsOneWidget);
    expect(session.calls, isEmpty);
  });

  testWidgets('the second step registers with the typed values', (
    tester,
  ) async {
    await pumpRegister(tester);
    await fillFirstStep(tester);

    await tester.enterText(find.byKey(const Key('register-code')), '123456');
    await tester.enterText(
      find.byKey(const Key('register-password')),
      'segredo123',
    );
    await tester.tap(find.byKey(const Key('register-submit')));
    await tester.pump();

    expect(session.calls.single, {
      'action': 'register',
      'name': 'Maria Joaquina',
      'phone': '841234567',
      'password': 'segredo123',
      'otp_code': '123456',
    });
  });

  testWidgets('an OTP error from the server is shown and the form stays', (
    tester,
  ) async {
    await pumpRegister(
      tester,
      error: const ApiException(
        code: 'otp_invalid',
        message: 'Código inválido ou expirado.',
        statusCode: 422,
      ),
    );
    await fillFirstStep(tester);

    await tester.enterText(find.byKey(const Key('register-code')), '000000');
    await tester.enterText(
      find.byKey(const Key('register-password')),
      'segredo123',
    );
    await tester.tap(find.byKey(const Key('register-submit')));
    await tester.pump();

    expect(find.text('Código inválido ou expirado.'), findsOneWidget);
    expect(find.byKey(const Key('register-code')), findsOneWidget);
  });
}
