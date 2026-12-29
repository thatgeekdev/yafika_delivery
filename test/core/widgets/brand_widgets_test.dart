import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/core/theme/app_colors.dart';
import 'package:yafika_delivery/core/theme/app_theme.dart';
import 'package:yafika_delivery/core/widgets/brand_widgets.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(body: Center(child: child)),
  );

  testWidgets('StatusPill mostra a etiqueta uma só vez', (tester) async {
    await tester.pumpWidget(
      host(const StatusPill(label: 'Aberta', color: AppColors.success)),
    );

    expect(find.text('Aberta'), findsOneWidget);
  });

  testWidgets('BrandHeader mostra o conteúdo', (tester) async {
    await tester.pumpWidget(host(const BrandHeader(child: Text('Olá'))));

    expect(find.text('Olá'), findsOneWidget);
  });

  test('o tema usa o dourado como cor secundária nos dois modos', () {
    expect(AppTheme.light().colorScheme.secondary, AppColors.gold);
    expect(AppTheme.dark().colorScheme.secondary, AppColors.gold);
  });
}
