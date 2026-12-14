import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/core/network/api_client.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/core/network/dio_factory.dart';

import '../../support/fake_http_adapter.dart';

ApiClient clientWith(FakeHttpAdapter adapter) =>
    ApiClient(createDio(baseUrl: 'http://api.test/api/v1', adapter: adapter));

void main() {
  group('ApiClient', () {
    test('returns data and meta from a success envelope', () async {
      final adapter = FakeHttpAdapter(
        (_) async => jsonResponse(
          {
            'data': {'status': 'ok'},
            'meta': {'page': 1},
          },
          200,
          headers: {
            'x-request-id': ['srv-12345678'],
          },
        ),
      );

      final response = await clientWith(adapter).get('/health');

      expect(response.dataAsMap['status'], 'ok');
      expect(response.meta['page'], 1);
      expect(response.requestId, 'srv-12345678');
    });

    test('sends Accept: application/json and a safe X-Request-Id', () async {
      final adapter = FakeHttpAdapter(
        (_) async => jsonResponse({'data': null}, 200),
      );

      await clientWith(adapter).get('/health');

      final headers = adapter.requests.single.headers;
      expect(headers['Accept'], 'application/json');
      expect(
        headers['X-Request-Id'],
        matches(RegExp(r'^app-[0-9a-f]{24}$')),
      );
    });

    test('turns the error envelope into an ApiException', () async {
      final adapter = FakeHttpAdapter(
        (_) async => jsonResponse({
          'error': {
            'code': 'validation_failed',
            'message': 'Os dados enviados não são válidos.',
            'details': {
              'fields': {
                'phone': ['O telefone é obrigatório.'],
              },
            },
            'request_id': 'srv-abcdef12',
          },
        }, 422),
      );

      await expectLater(
        clientWith(adapter).post('/auth/register', data: {}),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'validation_failed')
              .having((e) => e.statusCode, 'statusCode', 422)
              .having((e) => e.requestId, 'requestId', 'srv-abcdef12')
              .having((e) => e.fieldErrors['phone'], 'phone errors', [
                'O telefone é obrigatório.',
              ]),
        ),
      );
    });

    test('reports a missing connection as network_error', () async {
      final adapter = FakeHttpAdapter(
        (_) async => throw const SocketException('Connection refused'),
      );

      await expectLater(
        clientWith(adapter).get('/health'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', ApiException.networkError)
              .having((e) => e.isConnectivityProblem, 'connectivity', true),
        ),
      );
    });

    test('reports a timeout as timeout', () async {
      final adapter = FakeHttpAdapter(
        (options) async => throw DioException.receiveTimeout(
          timeout: const Duration(seconds: 20),
          requestOptions: options,
        ),
      );

      await expectLater(
        clientWith(adapter).get('/health'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            ApiException.timeout,
          ),
        ),
      );
    });

    test('rejects a response that is not the agreed envelope', () async {
      final adapter = FakeHttpAdapter(
        (_) async => jsonResponse({'unexpected': true}, 200),
      );

      await expectLater(
        clientWith(adapter).get('/health'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            ApiException.invalidResponse,
          ),
        ),
      );
    });

    test('an error status without an envelope is an invalid response', () async {
      final adapter = FakeHttpAdapter(
        (_) async => ResponseBody.fromString('<html>Bad gateway</html>', 502),
      );

      await expectLater(
        clientWith(adapter).get('/health'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', ApiException.invalidResponse)
              .having((e) => e.statusCode, 'statusCode', 502),
        ),
      );
    });
  });
}
