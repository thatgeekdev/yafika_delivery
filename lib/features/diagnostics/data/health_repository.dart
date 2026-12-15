import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/network_providers.dart';
import 'health_status.dart';

class HealthRepository {
  HealthRepository(this._api);

  final ApiClient _api;

  /// Calls GET /health. A 503 still carries the status envelope ("degraded"),
  /// so it is read as a normal answer instead of an error.
  Future<HealthStatus> fetch() async {
    final response = await _api.get(
      '/health',
      options: Options(
        validateStatus: (status) =>
            status != null && (status < 400 || status == 503),
      ),
    );

    return HealthStatus.fromJson(
      response.dataAsMap,
      requestId: response.requestId,
    );
  }
}

final healthRepositoryProvider = Provider<HealthRepository>(
  (ref) => HealthRepository(ref.watch(apiClientProvider)),
);
