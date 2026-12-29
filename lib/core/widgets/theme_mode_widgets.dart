import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/theme_mode_controller.dart';

String themeModeLabel(ThemeMode mode) => switch (mode) {
  ThemeMode.light => 'Claro',
  ThemeMode.dark => 'Escuro',
  ThemeMode.system => 'Automático',
};

IconData themeModeIcon(ThemeMode mode) => switch (mode) {
  ThemeMode.light => Icons.light_mode_outlined,
  ThemeMode.dark => Icons.dark_mode_outlined,
  ThemeMode.system => Icons.brightness_auto_outlined,
};

/// Botão de ícone com menu: Claro, Escuro ou Automático. Para barras de topo.
class ThemeModeButton extends ConsumerWidget {
  const ThemeModeButton({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);

    return PopupMenuButton<ThemeMode>(
      key: const Key('theme-mode-button'),
      tooltip: 'Aspecto da aplicação',
      icon: Icon(themeModeIcon(mode), color: color),
      initialValue: mode,
      onSelected: (value) => ref.read(themeModeProvider.notifier).set(value),
      itemBuilder: (context) => [
        for (final option in ThemeMode.values)
          PopupMenuItem<ThemeMode>(
            value: option,
            child: Row(
              children: [
                Icon(themeModeIcon(option), size: 20),
                const SizedBox(width: 12),
                Text(themeModeLabel(option)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Selector em linha, para o ecrã da conta.
class ThemeModeSelector extends ConsumerWidget {
  const ThemeModeSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Aspecto', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<ThemeMode>(
          key: const Key('theme-mode-selector'),
          showSelectedIcon: false,
          segments: [
            for (final option in ThemeMode.values)
              ButtonSegment<ThemeMode>(
                value: option,
                icon: Icon(themeModeIcon(option)),
                label: Text(themeModeLabel(option)),
              ),
          ],
          selected: {mode},
          onSelectionChanged: (value) =>
              ref.read(themeModeProvider.notifier).set(value.first),
        ),
      ],
    );
  }
}
