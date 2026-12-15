import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/config_providers.dart';
import '../../../core/config/env.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../data/health_repository.dart';
import '../data/health_status.dart';

/// One check per screen visit; "Tentar novamente" runs it again.
/// Automatic retries are off: the person decides when to retry.
final healthStatusProvider = FutureProvider.autoDispose<HealthStatus>(
  (ref) => ref.watch(healthRepositoryProvider).fetch(),
  retry: (retryCount, error) => null,
);

/// Hidden support screen (long-press the logo on the home screen).
class DiagnosticsScreen extends ConsumerWidget {
  const DiagnosticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final health = ref.watch(healthStatusProvider);
    final flavor = ref.watch(appFlavorProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Diagnóstico')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _InfoTile(label: 'App', value: flavor.appName),
          _InfoTile(label: 'Ambiente da app', value: Env.appEnv),
          _InfoTile(label: 'Endereço da API', value: ref.watch(apiBaseUrlProvider)),
          const Divider(height: 32),
          health.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            data: (status) => _HealthResult(status: status),
            error: (error, _) => _HealthError(error: error),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: health.isLoading
                ? null
                : () => ref.invalidate(healthStatusProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('Tentar novamente'),
          ),
        ],
      ),
    );
  }
}

class _HealthResult extends StatelessWidget {
  const _HealthResult({required this.status});

  final HealthStatus status;

  @override
  Widget build(BuildContext context) {
    final ok = status.isOk;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StatusBanner(
          icon: ok ? Icons.check_circle : Icons.warning_amber_rounded,
          color: ok ? AppColors.success : AppColors.warning,
          text: ok ? 'API OK' : 'API com problemas',
        ),
        const SizedBox(height: 8),
        _InfoTile(label: 'Versão do servidor', value: status.version),
        _InfoTile(label: 'Ambiente do servidor', value: status.environment),
        _InfoTile(
          label: 'Base de dados',
          value: status.databaseOk ? 'Disponível' : 'Indisponível',
        ),
        if (status.requestId != null)
          _InfoTile(label: 'ID do pedido', value: status.requestId!),
      ],
    );
  }
}

class _HealthError extends StatelessWidget {
  const _HealthError({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    final apiError = error is ApiException ? error as ApiException : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StatusBanner(
          icon: Icons.cloud_off_rounded,
          color: Theme.of(context).colorScheme.error,
          text: 'Sem resposta da API',
        ),
        const SizedBox(height: 8),
        Text(apiError?.message ?? 'Ocorreu um erro inesperado.'),
        if (apiError != null) ...[
          const SizedBox(height: 8),
          _InfoTile(label: 'Código', value: apiError.code),
          if (apiError.requestId != null)
            _InfoTile(label: 'ID do pedido', value: apiError.requestId!),
        ],
      ],
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 32),
        const SizedBox(width: 12),
        Text(
          text,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(color: color),
        ),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(label),
      subtitle: SelectableText(value),
    );
  }
}
