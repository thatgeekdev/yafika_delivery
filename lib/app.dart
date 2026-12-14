import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/config_providers.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

class YafikaApp extends ConsumerWidget {
  const YafikaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flavor = ref.watch(appFlavorProvider);

    return MaterialApp.router(
      title: flavor.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      locale: const Locale('pt', 'MZ'),
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
