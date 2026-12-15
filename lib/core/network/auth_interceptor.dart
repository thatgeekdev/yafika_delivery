import 'dart:async';

import 'package:dio/dio.dart';

import '../session/token_store.dart';

/// Sends the session token on every request and ends the session when the
/// server says the token is no longer valid.
///
/// Requests that must not carry a token (login, register...) set
/// [skipAuthKey] in `Options.extra`.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required TokenStore tokenStore, this.onUnauthorized})
    : _tokenStore = tokenStore;

  static const String skipAuthKey = 'skipAuth';

  final TokenStore _tokenStore;

  /// Called after the stored token was cleared because of a 401.
  final FutureOr<void> Function()? onUnauthorized;

  bool _skips(RequestOptions options) => options.extra[skipAuthKey] == true;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_skips(options)) {
      final token = await _tokenStore.read();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final hadToken = err.requestOptions.headers.containsKey('Authorization');

    if (err.response?.statusCode == 401 &&
        !_skips(err.requestOptions) &&
        hadToken) {
      await _tokenStore.clear();
      await onUnauthorized?.call();
    }
    handler.next(err);
  }
}
