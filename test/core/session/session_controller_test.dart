import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/core/network/api_client.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/core/network/dio_factory.dart';
import 'package:yafika_delivery/core/network/network_providers.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/core/session/token_store.dart';

import '../../support/fake_http_adapter.dart';

const userJson = {
  'id': 12,
  'name': 'Maria Joaquina',
  'phone': '+258841234567',
  'status': 'active',
  'roles': ['cliente'],
};

ProviderContainer containerWith(
  FakeHttpAdapter adapter,
  InMemoryTokenStore store,
) {
  final container = ProviderContainer(
    overrides: [
      appFlavorProvider.overrideWithValue(AppFlavor.cliente),
      tokenStoreProvider.overrideWithValue(store),
      dioProvider.overrideWith((ref) {
        return createDio(
          baseUrl: 'http://api.test/api/v1',
          adapter: adapter,
          tokenStore: store,
          onUnauthorized: () =>
              ref.read(sessionControllerProvider.notifier).expire(),
        );
      }),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Future<SessionState> settle(ProviderContainer container) async {
  container.read(sessionControllerProvider);
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
  return container.read(sessionControllerProvider);
}

void main() {
  test('starts signed out when there is no stored token', () async {
    final container = containerWith(
      FakeHttpAdapter((_) async => jsonResponse({'data': {}}, 200)),
      InMemoryTokenStore(),
    );

    expect(await settle(container), isA<SignedOut>());
  });

  test('restores the session from a valid stored token', () async {
    final container = containerWith(
      FakeHttpAdapter((_) async => jsonResponse({'data': userJson}, 200)),
      InMemoryTokenStore('tok-1'),
    );

    final state = await settle(container);

    expect(state, isA<SignedIn>());
    expect((state as SignedIn).user.firstName, 'Maria');
  });

  test('a revoked token ends up signed out and cleared', () async {
    final store = InMemoryTokenStore('revoked');
    final container = containerWith(
      FakeHttpAdapter(
        (_) async => jsonResponse({
          'error': {'code': 'unauthenticated', 'message': 'x'},
        }, 401),
      ),
      store,
    );

    expect(await settle(container), isA<SignedOut>());
    expect(await store.read(), isNull);
  });

  test('login signs in and logout signs out', () async {
    final store = InMemoryTokenStore();
    final container = containerWith(
      FakeHttpAdapter((options) async {
        if (options.path == '/auth/login') {
          return jsonResponse({
            'data': {'token': 'tok-9', 'user': userJson},
          }, 200);
        }
        return ResponseBody.fromString('', 204);
      }),
      store,
    );
    await settle(container);

    await container
        .read(sessionControllerProvider.notifier)
        .login(phone: '841234567', password: 'segredo123');
    expect(container.read(sessionControllerProvider), isA<SignedIn>());
    expect(await store.read(), 'tok-9');

    await container.read(sessionControllerProvider.notifier).logout();
    expect(container.read(sessionControllerProvider), isA<SignedOut>());
    expect(await store.read(), isNull);
  });

  test('a 401 on any later request signs the user out', () async {
    final store = InMemoryTokenStore('tok-1');
    var revoked = false;
    final container = containerWith(
      FakeHttpAdapter((options) async {
        if (revoked) {
          return jsonResponse({
            'error': {'code': 'unauthenticated', 'message': 'x'},
          }, 401);
        }
        return jsonResponse({'data': userJson}, 200);
      }),
      store,
    );
    expect(await settle(container), isA<SignedIn>());

    revoked = true;
    await expectLater(
      container.read(apiClientProvider).get('/me'),
      throwsA(isA<ApiException>()),
    );

    expect(container.read(sessionControllerProvider), isA<SignedOut>());
    expect(await store.read(), isNull);
  });
}
