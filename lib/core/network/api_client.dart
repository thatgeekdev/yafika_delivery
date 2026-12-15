import 'package:dio/dio.dart';

import 'api_exception.dart';

/// A successful API answer: the `data` and `meta` parts of the envelope.
class ApiResponse {
  const ApiResponse({
    required this.data,
    this.meta = const {},
    this.statusCode,
    this.requestId,
  });

  final Object? data;
  final Map<String, Object?> meta;
  final int? statusCode;
  final String? requestId;

  /// `data` as a JSON object; throws [ApiException] if it is not one.
  Map<String, Object?> get dataAsMap {
    final value = data;
    if (value is Map) {
      return value.map((key, v) => MapEntry(key.toString(), v));
    }
    throw ApiException(
      code: ApiException.invalidResponse,
      message: 'O servidor respondeu de forma inesperada.',
      statusCode: statusCode,
      requestId: requestId,
    );
  }
}

/// Thin wrapper around Dio that speaks the Yafika envelope:
/// success → [ApiResponse]; any failure → [ApiException].
class ApiClient {
  ApiClient(this._dio);

  final Dio _dio;

  Future<ApiResponse> get(
    String path, {
    Map<String, Object?>? query,
    Options? options,
  }) {
    return _send(
      () => _dio.get<Object?>(path, queryParameters: query, options: options),
    );
  }

  Future<ApiResponse> post(
    String path, {
    Object? data,
    Map<String, Object?>? query,
    Options? options,
  }) {
    return _send(
      () => _dio.post<Object?>(
        path,
        data: data,
        queryParameters: query,
        options: options,
      ),
    );
  }

  Future<ApiResponse> patch(String path, {Object? data, Options? options}) {
    return _send(() => _dio.patch<Object?>(path, data: data, options: options));
  }

  Future<ApiResponse> delete(String path, {Options? options}) {
    return _send(() => _dio.delete<Object?>(path, options: options));
  }

  Future<ApiResponse> _send(Future<Response<Object?>> Function() call) async {
    try {
      final response = await call();
      return _unwrap(response);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  ApiResponse _unwrap(Response<Object?> response) {
    final body = response.data;
    final requestId = response.headers.value('x-request-id');

    if (response.statusCode == 204) {
      return ApiResponse(
        data: null,
        statusCode: response.statusCode,
        requestId: requestId,
      );
    }

    if (body is Map && body.containsKey('data')) {
      final meta = body['meta'];
      return ApiResponse(
        data: body['data'],
        meta: meta is Map
            ? meta.map((key, value) => MapEntry(key.toString(), value))
            : const {},
        statusCode: response.statusCode,
        requestId: requestId,
      );
    }

    throw ApiException(
      code: ApiException.invalidResponse,
      message: 'O servidor respondeu de forma inesperada.',
      statusCode: response.statusCode,
      requestId: requestId,
    );
  }
}
