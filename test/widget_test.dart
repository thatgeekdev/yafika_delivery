import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/app.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/core/location/location_service.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/features/catalog/data/catalog_repository.dart';
import 'package:yafika_delivery/features/courier/data/courier_repository.dart';
import 'package:yafika_delivery/features/diagnostics/data/health_repository.dart';
import 'package:yafika_delivery/features/diagnostics/data/health_status.dart';
import 'package:yafika_delivery/features/home/home_screen.dart';
import 'package:yafika_delivery/features/order/data/order_repository.dart';

import 'support/catalog_fakes.dart';
import 'support/courier_fakes.dart';
import 'support/order_fakes.dart';
import 'support/screen.dart';
import 'support/session_fakes.dart';

void main() {
  testWidgets('the customer app starts on the stores', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appFlavorProvider.overrideWithValue(AppFlavor.cliente),
          signedInSession(),
          catalogRepositoryProvider.overrideWithValue(FakeCatalogRepository()),
          orderRepositoryProvider.overrideWithValue(FakeOrderRepository()),
        ],
        child: const YafikaApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pizzaria Beira'), findsOneWidget);
  });

  testWidgets('the courier app starts on the courier home', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appFlavorProvider.overrideWithValue(AppFlavor.entregador),
          sessionControllerProvider.overrideWith(() => FakeSession(const SignedIn(courierUser))),
          courierRepositoryProvider.overrideWithValue(FakeCourierRepository()),
          locationServiceProvider.overrideWithValue(FakeLocation()),
        ],
        child: const YafikaApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Yafika Entregador'), findsOneWidget);
    expect(find.byKey(const Key('courier-online')), findsOneWidget);
  });

  testWidgets('the account tab shows the brand and the slogan', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appFlavorProvider.overrideWithValue(AppFlavor.cliente),
          signedInSession(),
          catalogRepositoryProvider.overrideWithValue(FakeCatalogRepository()),
          orderRepositoryProvider.overrideWithValue(FakeOrderRepository()),
        ],
        child: const YafikaApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('tab-account')));
    await tester.pumpAndSettle();

    expect(find.text(HomeScreen.slogan), findsOneWidget);
    expect(find.text(AppFlavor.cliente.audienceLabel), findsOneWidget);
  });

  testWidgets('long-pressing the logo opens the diagnostics screen', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appFlavorProvider.overrideWithValue(AppFlavor.cliente),
          signedInSession(),
          catalogRepositoryProvider.overrideWithValue(FakeCatalogRepository()),
          orderRepositoryProvider.overrideWithValue(FakeOrderRepository()),
          healthRepositoryProvider.overrideWithValue(_OkHealthRepository()),
        ],
        child: const YafikaApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('tab-account')));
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
