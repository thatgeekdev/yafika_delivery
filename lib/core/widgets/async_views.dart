import 'package:flutter/material.dart';

import '../network/api_exception.dart';

/// Friendly message for any error a screen may receive.
String friendlyError(Object error) {
  if (error is ApiException) return error.message;
  return 'Ocorreu um erro inesperado. Tente novamente.';
}

/// Error with a retry button; never shows technical text.
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final isOffline = error is ApiException &&
        (error as ApiException).isConnectivityProblem;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _IconBadge(
              icon: isOffline
                  ? Icons.wifi_off_rounded
                  : Icons.error_outline_rounded,
            ),
            const SizedBox(height: 12),
            Text(
              friendlyError(error),
              textAlign: TextAlign.center,
              key: const Key('error-message'),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              key: const Key('retry'),
              onPressed: onRetry,
              child: const Text('Tentar de novo'),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.message, this.icon});

  final String message;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _IconBadge(icon: icon ?? Icons.search_off_rounded),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

/// Ícone grande dentro de um círculo suave, para estados vazios e de erro.
class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      width: 88,
      height: 88,
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 40, color: scheme.primary),
    );
  }
}
