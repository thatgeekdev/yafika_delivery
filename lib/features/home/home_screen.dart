import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_flavor.dart';
import '../../core/config/config_providers.dart';
import '../../core/router/app_router.dart';
import '../../core/session/session_controller.dart';
import '../../core/widgets/brand_widgets.dart';
import '../../core/widgets/theme_mode_widgets.dart';
import '../notifications/presentation/notification_providers.dart';

/// First screen of both apps while the real flows are being built.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const String slogan = 'Fast. Reliable. Delivered.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flavor = ref.watch(appFlavorProvider);
    final theme = Theme.of(context);
    final session = ref.watch(sessionControllerProvider);

    return Scaffold(
      appBar: Navigator.of(context).canPop() ? AppBar() : null,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Long-press opens the hidden diagnostics screen (support).
                GestureDetector(
                  key: const Key('home-logo'),
                  onLongPress: () => context.push(AppRoutes.diagnostics),
                  child: const BrandMark(size: 96),
                ),
                const SizedBox(height: 16),
                Text(
                  'Yafika',
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  slogan,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                Chip(label: Text(flavor.audienceLabel)),
                const SizedBox(height: 24),
                const ThemeModeSelector(),
                if (session is SignedIn) ...[
                  const SizedBox(height: 24),
                  Text(
                    'Olá, ${session.user.firstName}!',
                    key: const Key('home-greeting'),
                    style: theme.textTheme.titleLarge,
                  ),
                  if (flavor == AppFlavor.cliente) ...[
                    TextButton(
                      key: const Key('home-addresses'),
                      onPressed: () => context.push(AppRoutes.addresses),
                      child: const Text('As minhas moradas'),
                    ),
                    TextButton(
                      key: const Key('home-orders'),
                      onPressed: () => context.push(AppRoutes.orders),
                      child: const Text('Os meus pedidos'),
                    ),
                  ],
                  TextButton(
                    key: const Key('home-notifications'),
                    onPressed: () => context.push(AppRoutes.notifications),
                    child: Badge(
                      isLabelVisible:
                          (ref.watch(unreadNotificationsProvider).valueOrNull ?? 0) > 0,
                      label: Text('${ref.watch(unreadNotificationsProvider).valueOrNull ?? 0}'),
                      offset: const Offset(18, -6),
                      child: const Text('Notificações'),
                    ),
                  ),
                  TextButton(
                    key: const Key('home-logout'),
                    onPressed: () =>
                        ref.read(sessionControllerProvider.notifier).logout(),
                    child: const Text('Sair'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
