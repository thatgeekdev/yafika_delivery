import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/session/session_controller.dart';
import '../../../core/widgets/async_views.dart';
import '../data/application_repository.dart';
import 'courier_home_screen.dart';
import 'onboarding_screen.dart';

/// Decides what a signed-in courier sees: the home once approved, otherwise
/// the application form or the status of the application.
class CourierGate extends ConsumerWidget {
  const CourierGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);

    // The role is given when the application is approved: nothing to ask.
    if (session is SignedIn && session.user.hasRole('entregador')) {
      return const CourierHomeScreen();
    }

    final application = ref.watch(courierApplicationProvider);

    return application.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('Yafika Entregador')),
        body: ErrorView(error: e, onRetry: () => ref.invalidate(courierApplicationProvider)),
      ),
      data: (app) {
        if (app == null || app.isRejected) return OnboardingScreen(rejected: app);
        if (app.isApproved) return const CourierHomeScreen();
        return const _PendingScreen();
      },
    );
  }
}

class _PendingScreen extends ConsumerWidget {
  const _PendingScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Yafika Entregador'),
        actions: [
          IconButton(
            key: const Key('home-logout'),
            tooltip: 'Sair',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => ref.read(sessionControllerProvider.notifier).logout(),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.hourglass_top_rounded, size: 64, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text(
                'A sua candidatura está em análise',
                key: const Key('application-pending'),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'A equipa Yafika vai ver os seus documentos. Quando for aprovado, abra a app outra vez e comece a receber entregas.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              OutlinedButton(
                key: const Key('application-refresh'),
                onPressed: () => ref.invalidate(courierApplicationProvider),
                child: const Text('Verificar agora'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
