import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/core/router/app_router.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';

import '../../support/session_fakes.dart';

void main() {
  const signedIn = SignedIn(testUser);

  test('while the session is being checked, everything waits on the splash', () {
    expect(
      sessionRedirect(const SessionLoading(), AppRoutes.home),
      AppRoutes.splash,
    );
    expect(
      sessionRedirect(const SessionLoading(), AppRoutes.login),
      AppRoutes.splash,
    );
    expect(sessionRedirect(const SessionLoading(), AppRoutes.splash), isNull);
  });

  test('signed out: protected screens go to login', () {
    expect(sessionRedirect(const SignedOut(), AppRoutes.home), AppRoutes.login);
    expect(
      sessionRedirect(const SignedOut(), AppRoutes.splash),
      AppRoutes.login,
    );
  });

  test('signed out: login, register and reset stay reachable', () {
    for (final path in AppRoutes.public) {
      expect(sessionRedirect(const SignedOut(), path), isNull);
    }
  });

  test('signed in: auth screens and splash go home', () {
    for (final path in [...AppRoutes.public, AppRoutes.splash]) {
      expect(sessionRedirect(signedIn, path), AppRoutes.home);
    }
  });

  test('signed in: the app itself stays reachable', () {
    expect(sessionRedirect(signedIn, AppRoutes.home), isNull);
  });

  test('diagnostics is reachable in every state', () {
    for (final state in <SessionState>[
      const SessionLoading(),
      const SignedOut(),
      signedIn,
    ]) {
      expect(sessionRedirect(state, AppRoutes.diagnostics), isNull);
    }
  });

  test('guest browsing lets visitors see home and stores, nothing else', () {
    for (final path in [AppRoutes.home, '/lojas/3']) {
      expect(
        sessionRedirect(const SignedOut(), path, guestBrowsing: true),
        isNull,
      );
    }
    expect(
      sessionRedirect(const SignedOut(), AppRoutes.account, guestBrowsing: true),
      AppRoutes.login,
    );
    // Without guest browsing (courier app) home needs an account.
    expect(sessionRedirect(const SignedOut(), AppRoutes.home), AppRoutes.login);
  });
}
