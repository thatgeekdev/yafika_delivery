import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../session/token_store.dart';
import 'auth_interceptor.dart';
import 'request_id_interceptor.dart';

/// Builds the Dio instance used for every call to the Yafika API.
Dio createDio({
  required String baseUrl,
  HttpClientAdapter? adapter,
  TokenStore? tokenStore,
  FutureOr<void> Function()? onUnauthorized,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      sendTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 20),
      responseType: ResponseType.json,
      headers: {'Accept': 'application/json'},
    ),
  );

  if (adapter != null) {
    dio.httpClientAdapter = adapter;
  }

  dio.interceptors.add(RequestIdInterceptor());

  if (tokenStore != null) {
    dio.interceptors.add(
      AuthInterceptor(tokenStore: tokenStore, onUnauthorized: onUnauthorized),
    );
  }

  if (kDebugMode) {
    // Method, URL and status only: bodies may carry personal data or tokens.
    dio.interceptors.add(
      LogInterceptor(
        requestHeader: false,
        requestBody: false,
        responseHeader: false,
        responseBody: false,
        logPrint: (line) => debugPrint(line.toString()),
      ),
    );
  }

  return dio;
}
