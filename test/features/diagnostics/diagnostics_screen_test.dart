import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/core/network/api_client.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/core/network/dio_factory.dart';
import 'package:yafika_delivery/core/network/network_providers.dart';
import 'package:yafika_delivery/features/diagnostics/data/health_repository.dart';
import 'package:yafika_delivery/features/diagnostics/data/health_status.dart';
import 'package:yafika_delivery/features/diagnostics/presentation/diagnostics_screen.dart';

import '../../support/fake_http_adapter.dart';

class FakeHealthRepository implements HealthRepository {
  FakeHealthRepository(this.answer);

  Future<HealthStatus> Function() answer;
  int calls = 0;

  @override
  Future<HealthStatus> fetch() {
    calls++;
    return answer();
  }
}

Future<void> pumpScreen(WidgetTester tester, HealthRepository repository) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [
        appFlavorProvider.overrideWithValue(AppFlavor.cliente),
        apiBaseUrlProvider.overrideWithValue('http://api.test/api/v1'),
        healthRepositoryProvider.overrideWithValue(repository),
      ],
      child: const MaterialApp(home: DiagnosticsScreen()),
    ),
  );
}

const okStatus = HealthStatus(
  status: 'ok',
  version: '0.1.0',
  environment: 'local',
  databaseOk: true,
);

void main() {
  testWidgets('shows API OK when the server answers', (tester) async {
    await pumpScreen(tester, FakeHealthRepository(() async => okStatus));
    await tester.pumpAndSettle();

    expect(find.text('API OK'), findsOneWidget);
    expect(find.text('0.1.0'), findsOneWidget);
    expect(find.text('http://api.test/api/v1'), findsOneWidget);
  });

  testWidgets('shows a degraded server', (tester) async {
    await pumpScreen(
      tester,
      FakeHealthRepository(
        () async => const HealthStatus(
          status: 'degraded',
          version: '0.1.0',
          environment: 'local',
          databaseOk: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('API com problemas'), findsOneWidget);
    expect(find.text('Indisponível'), findsOneWidget);
  });

  testWidgets('shows the error and retries on demand', (tester) async {
    final repository = FakeHealthRepository(
      () async => throw const ApiException(
        code: ApiException.networkError,
        message: 'Sem ligação ao servidor. Verifique a internet.',
      ),
    );

    await pumpScreen(tester, repository);
    await tester.pumpAndSettle();

    expect(find.text('Sem resposta da API'), findsOneWidget);
    expect(find.text(ApiException.networkError), findsOneWidget);
    expect(repository.calls, 1);

    repository.answer = () async => okStatus;
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();

    expect(find.text('API OK'), findsOneWidget);
    expect(repository.calls, 2);
  });

  test('HealthRepository reads a 503 degraded answer as a status', () async {
    final adapter = FakeHttpAdapter(
      (_) async => jsonResponse({
        'data': {
          'status': 'degraded',
          'version': '0.1.0',
          'environment': 'production',
          'checks': {'database': 'unavailable'},
          'time': '2026-12-07T02:00:00+00:00',
        },
      }, 503),
    );
    final repository = HealthRepository(
      ApiClient(createDio(baseUrl: 'http://api.test/api/v1', adapter: adapter)),
    );

    final status = await repository.fetch();

    expect(status.isOk, isFalse);
    expect(status.databaseOk, isFalse);
    expect(status.serverTime, DateTime.utc(2026, 12, 7, 2));
  });
}
