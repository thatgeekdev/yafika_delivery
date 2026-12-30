import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/core/network/api_client.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/core/network/dio_factory.dart';
import 'package:yafika_delivery/core/session/token_store.dart';
import 'package:yafika_delivery/features/auth/data/auth_repository.dart';
import 'package:yafika_delivery/features/auth/data/auth_user.dart';

import '../../support/fake_http_adapter.dart';

const userJson = {
  'id': 12,
  'name': 'Maria Joaquina',
  'phone': '+258841234567',
  'email': null,
  'status': 'active',
  'roles': ['cliente'],
};

void main() {
  late InMemoryTokenStore store;

  AuthRepository repo(FakeHttpAdapter adapter) {
    final dio = createDio(
      baseUrl: 'http://api.test/api/v1',
      adapter: adapter,
      tokenStore: store,
    );
    return AuthRepository(
      api: ApiClient(dio),
      tokenStore: store,
      deviceName: 'Yafika',
    );
  }

  setUp(() => store = InMemoryTokenStore());

  test('login stores the token and returns the user', () async {
    final adapter = FakeHttpAdapter(
      (_) async => jsonResponse({
        'data': {
          'token': 'tok-1',
          'token_type': 'Bearer',
          'expires_at': '2027-01-14T10:00:00+00:00',
          'user': userJson,
        },
      }, 200),
    );

    final user = await repo(adapter).login(
      phone: '84 123 4567',
      password: 'segredo123',
    );

    expect(user.name, 'Maria Joaquina');
    expect(user.firstName, 'Maria');
    expect(user.hasRole('cliente'), true);
    expect(await store.read(), 'tok-1');
    expect(adapter.requests.single.data, {
      'phone': '84 123 4567',
      'password': 'segredo123',
      'device_name': 'Yafika',
    });
  });

  test('wrong credentials surface as ApiException and store nothing', () async {
    final adapter = FakeHttpAdapter(
      (_) async => jsonResponse({
        'error': {
          'code': 'invalid_credentials',
          'message': 'Telefone ou palavra-passe incorrectos.',
        },
      }, 401),
    );

    await expectLater(
      repo(adapter).login(phone: '841234567', password: 'x'),
      throwsA(
        isA<ApiException>().having((e) => e.code, 'code', 'invalid_credentials'),
      ),
    );
    expect(await store.read(), isNull);
  });

  test('register sends the OTP code and starts the session', () async {
    final adapter = FakeHttpAdapter(
      (_) async => jsonResponse({
        'data': {'token': 'tok-2', 'user': userJson},
      }, 201),
    );

    await repo(adapter).register(
      name: 'Maria Joaquina',
      phone: '841234567',
      password: 'segredo123',
      otpCode: '123456',
    );

    expect(adapter.requests.single.path, '/auth/register');
    expect((adapter.requests.single.data as Map)['otp_code'], '123456');
    expect(await store.read(), 'tok-2');
  });

  test('requestOtp returns the cooldown the server announced', () async {
    final adapter = FakeHttpAdapter(
      (_) async => jsonResponse({
        'data': {'phone': '+258 84 *** 4567', 'expires_in': 300, 'resend_in': 60},
      }, 202),
    );

    final otp = await repo(adapter).requestOtp('841234567', OtpPurpose.register);

    expect(otp.resendIn, 60);
    expect(otp.maskedPhone, '+258 84 *** 4567');
    expect((adapter.requests.single.data as Map)['purpose'], 'register');
  });

  test('restore without a token does not call the server', () async {
    final adapter = FakeHttpAdapter((_) async => jsonResponse({'data': {}}, 200));

    expect(await repo(adapter).restore(), isNull);
    expect(adapter.requests, isEmpty);
  });

  test('restore returns the user while the token is valid', () async {
    await store.write('tok-1');
    final adapter = FakeHttpAdapter(
      (_) async => jsonResponse({'data': userJson}, 200),
    );

    final user = await repo(adapter).restore();

    expect(user?.id, 12);
    expect(adapter.requests.single.headers['Authorization'], 'Bearer tok-1');
  });

  test('restore clears an invalid token', () async {
    await store.write('old');
    final adapter = FakeHttpAdapter(
      (_) async => jsonResponse({
        'error': {'code': 'unauthenticated', 'message': 'x'},
      }, 401),
    );

    expect(await repo(adapter).restore(), isNull);
    expect(await store.read(), isNull);
  });

  test('restore offline keeps the token and reports the failure', () async {
    await store.write('tok-1');
    final adapter = FakeHttpAdapter(
      (options) async => throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      ),
    );

    await expectLater(
      repo(adapter).restore(),
      throwsA(
        isA<ApiException>().having((e) => e.isConnectivityProblem, 'offline', true),
      ),
    );
    expect(await store.read(), 'tok-1');
  });

  test('logout clears the token even when the server is unreachable', () async {
    await store.write('tok-1');
    final adapter = FakeHttpAdapter(
      (options) async => throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      ),
    );

    await repo(adapter).logout();

    expect(await store.read(), isNull);
  });

  group('profile photo', () {
    test('uploadAvatar sends the photo as multipart and returns the new avatar', () async {
      final tmp = await Directory.systemTemp.createTemp('avatar');
      final file = File('${tmp.path}/foto.jpg')..writeAsBytesSync([1, 2, 3]);
      addTearDown(() => tmp.delete(recursive: true));

      final adapter = FakeHttpAdapter(
        (_) async => jsonResponse({
          'data': {...userJson, 'avatar_url': 'http://api.test/media/7/abcdef123456'},
        }, 200),
      );

      final user = await repo(adapter).uploadAvatar(file.path);

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/me/avatar');
      expect(request.data, isA<FormData>());
      expect((request.data as FormData).files.single.key, 'photo');
      expect(user.avatarUrl, 'http://api.test/media/7/abcdef123456');
    });

    test('removeAvatar deletes it and the user has no photo', () async {
      final adapter = FakeHttpAdapter(
        (_) async => jsonResponse({'data': {...userJson, 'avatar_url': null}}, 200),
      );

      final user = await repo(adapter).removeAvatar();

      expect(adapter.requests.single.method, 'DELETE');
      expect(adapter.requests.single.path, '/me/avatar');
      expect(user.avatarUrl, isNull);
    });

    test('a user without avatar_url has no photo', () {
      expect(AuthUser.fromJson(userJson).avatarUrl, isNull);
    });
  });
}
