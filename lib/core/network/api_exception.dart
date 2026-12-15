import 'dart:io';

import 'package:dio/dio.dart';

/// Every failure talking to the Yafika API, normalised.
///
/// Server errors keep the stable `code` sent by the backend
/// (`validation_failed`, `unauthenticated`, `not_found`...), so screens can
/// react to the code and show [message] to the user. Failures that never
/// reached the server get one of the client-side codes below.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.details = const {},
    this.requestId,
  });

  /// No connection to the server (offline, DNS, server down).
  static const String networkError = 'network_error';

  /// The server took too long to answer.
  static const String timeout = 'timeout';

  /// The request was cancelled by the app.
  static const String cancelled = 'cancelled';

  /// The server answered something that is not the agreed envelope.
  static const String invalidResponse = 'invalid_response';

  /// Anything else.
  static const String unknown = 'unknown_error';

  final String code;
  final String message;
  final int? statusCode;
  final Map<String, Object?> details;

  /// Correlation id (X-Request-Id). Show it on error screens for support.
  final String? requestId;

  bool get isConnectivityProblem => code == networkError || code == timeout;

  bool get isUnauthenticated => code == 'unauthenticated';

  /// Validation messages per field, from `details.fields` (HTTP 422).
  Map<String, List<String>> get fieldErrors {
    final fields = details['fields'];
    if (fields is! Map) return const {};

    return {
      for (final entry in fields.entries)
        if (entry.value is List)
          entry.key.toString(): [
            for (final message in entry.value as List) message.toString(),
          ],
    };
  }

  factory ApiException.fromDioException(DioException e) {
    final requestId = e.response?.headers.value('x-request-id');

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return ApiException(
          code: timeout,
          message:
              'A ligação demorou demasiado. Verifique a internet e tente novamente.',
          requestId: requestId,
        );
      case DioExceptionType.connectionError:
      case DioExceptionType.badCertificate:
        return const ApiException(
          code: networkError,
          message: 'Sem ligação ao servidor. Verifique a internet.',
        );
      case DioExceptionType.cancel:
        return const ApiException(
          code: cancelled,
          message: 'O pedido foi cancelado.',
        );
      case DioExceptionType.badResponse:
        return _fromErrorResponse(e.response, requestId);
      // `unknown` and any type added by future Dio releases.
      default:
        if (e.error is SocketException || e.error is HttpException) {
          return const ApiException(
            code: networkError,
            message: 'Sem ligação ao servidor. Verifique a internet.',
          );
        }
        return ApiException(
          code: unknown,
          message: 'Ocorreu um erro inesperado. Tente novamente.',
          statusCode: e.response?.statusCode,
          requestId: requestId,
        );
    }
  }

  static ApiException _fromErrorResponse(
    Response<Object?>? response,
    String? headerRequestId,
  ) {
    final statusCode = response?.statusCode;
    final body = response?.data;
    final error = body is Map ? body['error'] : null;

    if (error is Map) {
      final details = error['details'];
      final requestId = error['request_id'];

      return ApiException(
        code: error['code']?.toString() ?? unknown,
        message:
            error['message']?.toString() ??
            'Ocorreu um erro inesperado. Tente novamente.',
        statusCode: statusCode,
        details: details is Map
            ? details.map((key, value) => MapEntry(key.toString(), value))
            : const {},
        requestId: requestId is String ? requestId : headerRequestId,
      );
    }

    return ApiException(
      code: invalidResponse,
      message: 'O servidor respondeu de forma inesperada.',
      statusCode: statusCode,
      requestId: headerRequestId,
    );
  }

  @override
  String toString() =>
      'ApiException($code, status: $statusCode, requestId: $requestId): $message';
}
