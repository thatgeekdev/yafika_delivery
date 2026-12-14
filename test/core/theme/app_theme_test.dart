import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/core/theme/app_colors.dart';
import 'package:yafika_delivery/core/theme/app_theme.dart';

void main() {
  test('o tema claro usa o vinho da marca como cor principal', () {
    final theme = AppTheme.light();

    expect(theme.colorScheme.primary, AppColors.wine);
    expect(theme.colorScheme.onPrimary, Colors.white);
    expect(theme.useMaterial3, isTrue);
  });

  test('o tema escuro mantém o Material 3 e brilho escuro', () {
    final theme = AppTheme.dark();

    expect(theme.brightness, Brightness.dark);
    expect(theme.useMaterial3, isTrue);
  });
}
