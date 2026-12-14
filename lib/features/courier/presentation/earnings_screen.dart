import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/money.dart';
import '../../../core/widgets/async_views.dart';
import '../data/courier_models.dart';
import 'courier_providers.dart';

/// Earnings of the courier: today, this week and day by day.
class EarningsScreen extends ConsumerWidget {
  const EarningsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final earnings = ref.watch(courierEarningsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Ganhos')),
      body: earnings.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () => ref.invalidate(courierEarningsProvider),
        ),
        data: (data) => RefreshIndicator(
          onRefresh: () => ref.refresh(courierEarningsProvider.future),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _Total(
                      keyName: 'earnings-today',
                      label: 'Hoje',
                      value: formatMoney(data.todayMinor, currency: data.currency),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Total(
                      keyName: 'earnings-week',
                      label: 'Esta semana',
                      value: formatMoney(data.weekMinor, currency: data.currency),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              for (final day in data.days) _DayTile(day: day, currency: data.currency),
            ],
          ),
        ),
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.keyName, required this.label, required this.value});

  final String keyName;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: theme.textTheme.labelLarge),
            const SizedBox(height: 4),
            Text(value, key: Key(keyName), style: theme.textTheme.titleLarge),
          ],
        ),
      ),
    );
  }
}

class _DayTile extends StatelessWidget {
  const _DayTile({required this.day, required this.currency});

  final EarningsDay day;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final parts = day.date.split('-');
    final label = parts.length == 3 ? '${parts[2]}/${parts[1]}/${parts[0]}' : day.date;
    final deliveries = day.deliveries == 1 ? '1 entrega' : '${day.deliveries} entregas';

    return ListTile(
      key: Key('earnings-day-${day.date}'),
      title: Text(label),
      subtitle: Text(deliveries),
      trailing: Text(formatMoney(day.amountMinor, currency: currency)),
    );
  }
}
