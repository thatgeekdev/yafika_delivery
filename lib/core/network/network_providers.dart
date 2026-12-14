import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';
import 'api_client.dart';
import 'dio_factory.dart';

final apiBaseUrlProvider = Provider<String>((ref) => Env.apiBaseUrl);

final dioProvider = Provider<Dio>((ref) {
  final dio = createDio(baseUrl: ref.watch(apiBaseUrlProvider));
  ref.onDispose(dio.close);
  return dio;
});

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(ref.watch(dioProvider)),
);
