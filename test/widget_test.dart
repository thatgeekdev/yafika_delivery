import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/app.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/features/catalog/data/catalog_repository.dart';
import 'package:yafika_delivery/features/diagnostics/data/health_repository.dart';
import 'package:yafika_delivery/features/diagnostics/data/health_status.dart';
import 'package:yafika_delivery/features/home/home_screen.dart';

import 'support/catalog_fakes.dart';
import 'support/session_fakes.dart';

void main() {
  for (final flavor in AppFlavor.values) {
    testWidgets('the ${flavor.name} app starts on the home screen', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appFlavorProvider.overrideWithValue(flavor),
            signedInSession(),
            catalogRepositoryProvider.overrideWithValue(FakeCatalogRepository()),
          ],
          child: const YafikaApp(),
        ),
      );
      await tester.pumpAndSettle();

      if (flavor == AppFlavor.cliente) {
        // Customers start on the stores.
        expect(find.text('Pizzaria Beira'), findsOneWidget);
      } else {
        expect(find.text('Yafika'), findsOneWidget);
        expect(find.text(HomeScreen.slogan), findsOneWidget);
        expect(find.text(flavor.audienceLabel), findsOneWidget);
      }
    });
  }

  testWidgets('long-pressing the logo opens the diagnostics screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appFlavorProvider.overrideWithValue(AppFlavor.entregador),
          signedInSession(),
          healthRepositoryProvider.overrideWithValue(_OkHealthRepository()),
        ],
        child: const YafikaApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.longPress(find.byKey(const Key('home-logo')));
    await tester.pumpAndSettle();

    expect(find.text('Diagnóstico'), findsOneWidget);
    expect(find.text('API OK'), findsOneWidget);
  });
}

class _OkHealthRepository implements HealthRepository {
  @override
  Future<HealthStatus> fetch() async => const HealthStatus(
    status: 'ok',
    version: '0.1.0',
    environment: 'local',
    databaseOk: true,
  );
}
