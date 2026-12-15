import 'dart:math';

import 'package:dio/dio.dart';

/// Sends an X-Request-Id with every request, so a failure seen in the app can
/// be matched with the server logs (the backend echoes the same id back).
class RequestIdInterceptor extends Interceptor {
  RequestIdInterceptor({Random? random}) : _random = random ?? Random.secure();

  static const String header = 'X-Request-Id';

  final Random _random;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers.putIfAbsent(header, _newId);
    handler.next(options);
  }

  /// `app-` followed by 24 hex characters (accepted by the backend's rule:
  /// 8–64 letters, digits, dashes or underscores).
  String _newId() {
    final buffer = StringBuffer('app-');
    for (var i = 0; i < 12; i++) {
      buffer.write(_random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }
}
