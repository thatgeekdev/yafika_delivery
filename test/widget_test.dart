import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/app.dart';
import 'package:yafika_delivery/core/config/app_flavor.dart';
import 'package:yafika_delivery/core/config/config_providers.dart';
import 'package:yafika_delivery/features/home/home_screen.dart';

void main() {
  for (final flavor in AppFlavor.values) {
    testWidgets('the ${flavor.name} app starts on the home screen', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appFlavorProvider.overrideWithValue(flavor)],
          child: const YafikaApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Yafika'), findsOneWidget);
      expect(find.text(HomeScreen.slogan), findsOneWidget);
      expect(find.text(flavor.audienceLabel), findsOneWidget);
    });
  }
}
