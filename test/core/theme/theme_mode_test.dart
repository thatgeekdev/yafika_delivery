import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yafika_delivery/core/theme/theme_mode_controller.dart';
import 'package:yafika_delivery/core/widgets/theme_mode_widgets.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('começa no modo automático e guarda a escolha', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(themeModeProvider), ThemeMode.system);

    await container.read(themeModeProvider.notifier).set(ThemeMode.dark);

    expect(container.read(themeModeProvider), ThemeMode.dark);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ThemeModeController.storageKey), 'dark');
  });

  test('recupera a escolha guardada ao abrir a app', () async {
    SharedPreferences.setMockInitialValues({
      ThemeModeController.storageKey: 'light',
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container.read(themeModeProvider);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(themeModeProvider), ThemeMode.light);
  });

  test('ignora valores guardados inválidos', () {
    expect(ThemeModeController.decode('roxo'), isNull);
    expect(ThemeModeController.decode(null), isNull);
    expect(ThemeModeController.decode('system'), ThemeMode.system);
  });

  testWidgets('o selector muda o modo', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: ThemeModeSelector())),
      ),
    );

    await tester.tap(find.text('Escuro'));
    await tester.pump();

    expect(container.read(themeModeProvider), ThemeMode.dark);
  });

  testWidgets('o botão da barra abre o menu e muda o modo', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(appBar: AppBar(actions: const [ThemeModeButton()])),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('theme-mode-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Claro').last);
    await tester.pumpAndSettle();

    expect(container.read(themeModeProvider), ThemeMode.light);
  });
}
