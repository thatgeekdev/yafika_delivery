import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/core/network/auth_interceptor.dart';
import 'package:yafika_delivery/core/network/dio_factory.dart';
import 'package:yafika_delivery/core/session/token_store.dart';

import '../../support/fake_http_adapter.dart';

const unauthenticated = {
  'error': {'code': 'unauthenticated', 'message': 'Sessão inválida.'},
};

void main() {
  late InMemoryTokenStore store;
  late int expired;

  Dio dioWith(FakeHttpAdapter adapter) => createDio(
    baseUrl: 'http://api.test/api/v1',
    adapter: adapter,
    tokenStore: store,
    onUnauthorized: () => expired++,
  );

  setUp(() {
    store = InMemoryTokenStore('abc123');
    expired = 0;
  });

  test('sends the stored token as a Bearer header', () async {
    final adapter = FakeHttpAdapter(
      (_) async => jsonResponse({'data': <String, Object?>{}}, 200),
    );

    await dioWith(adapter).get<Object?>('/me');

    expect(adapter.requests.single.headers['Authorization'], 'Bearer abc123');
  });

  test('sends no Authorization header when there is no token', () async {
    store = InMemoryTokenStore();
    final adapter = FakeHttpAdapter(
      (_) async => jsonResponse({'data': <String, Object?>{}}, 200),
    );

    await dioWith(adapter).get<Object?>('/health');

    expect(adapter.requests.single.headers.containsKey('Authorization'), false);
  });

  test('skipAuth requests never carry the token', () async {
    final adapter = FakeHttpAdapter(
      (_) async => jsonResponse({'data': <String, Object?>{}}, 200),
    );

    await dioWith(adapter).post<Object?>(
      '/auth/login',
      options: Options(extra: {AuthInterceptor.skipAuthKey: true}),
    );

    expect(adapter.requests.single.headers.containsKey('Authorization'), false);
  });

  test('a 401 clears the token and signals the session end', () async {
    final adapter = FakeHttpAdapter(
      (_) async => jsonResponse(unauthenticated, 401),
    );

    await expectLater(
      dioWith(adapter).get<Object?>('/me'),
      throwsA(isA<DioException>()),
    );

    expect(await store.read(), isNull);
    expect(expired, 1);
  });

  test('a 401 on a public request (wrong password) keeps the session', () async {
    final adapter = FakeHttpAdapter(
      (_) async => jsonResponse({
        'error': {'code': 'invalid_credentials', 'message': 'x'},
      }, 401),
    );

    await expectLater(
      dioWith(adapter).post<Object?>(
        '/auth/login',
        options: Options(extra: {AuthInterceptor.skipAuthKey: true}),
      ),
      throwsA(isA<DioException>()),
    );

    expect(await store.read(), 'abc123');
    expect(expired, 0);
  });

  test('other errors (403, 500) do not end the session', () async {
    final adapter = FakeHttpAdapter(
      (_) async => jsonResponse({
        'error': {'code': 'server_error', 'message': 'x'},
      }, 500),
    );

    await expectLater(
      dioWith(adapter).get<Object?>('/me'),
      throwsA(isA<DioException>()),
    );

    expect(await store.read(), 'abc123');
    expect(expired, 0);
  });
}
