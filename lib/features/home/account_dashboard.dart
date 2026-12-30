import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format/dates.dart';
import '../../core/format/money.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../courier/data/courier_models.dart';
import '../courier/presentation/courier_providers.dart';
import '../order/data/order_models.dart';
import '../order/presentation/order_providers.dart';

/// Numbers for the customer's account summary, worked out from the latest
/// orders the server sends (the 50 most recent).
class OrderStats {
  const OrderStats({
    required this.total,
    required this.delivered,
    required this.active,
    required this.cancelled,
    required this.spentMinor,
    required this.currency,
    required this.recent,
    this.favoriteStore,
    this.favoriteCount = 0,
  });

  final int total;
  final int delivered;
  final int active;
  final int cancelled;

  /// Only delivered orders count as money spent.
  final int spentMinor;
  final String currency;
  final List<Order> recent;
  final String? favoriteStore;
  final int favoriteCount;

  factory OrderStats.from(List<Order> orders) {
    final sorted = [...orders]..sort((a, b) => b.placedAt.compareTo(a.placedAt));
    final perStore = <String, int>{};
    for (final o in sorted) {
      final store = o.storeName;
      if (store != null && store.isNotEmpty) perStore[store] = (perStore[store] ?? 0) + 1;
    }
    final favorite = perStore.entries.isEmpty
        ? null
        : perStore.entries.reduce((a, b) => b.value > a.value ? b : a);

    return OrderStats(
      total: sorted.length,
      delivered: sorted.where((o) => o.status == 'completed').length,
      active: sorted.where((o) => o.isActive).length,
      cancelled: sorted.where((o) => o.status == 'cancelled' || o.status == 'rejected').length,
      spentMinor: sorted
          .where((o) => o.status == 'completed')
          .fold(0, (sum, o) => sum + o.totalMinor),
      currency: sorted.isEmpty ? 'MZN' : sorted.first.currency,
      recent: sorted.take(3).toList(),
      favoriteStore: favorite?.key,
      favoriteCount: favorite?.value ?? 0,
    );
  }
}

/// "O meu resumo": a small dashboard at the top of the customer's account.
class CustomerDashboard extends ConsumerWidget {
  const CustomerDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(ordersProvider);

    return orders.when(
      loading: () => const _DashboardSkeleton(),
      error: (_, _) => _DashboardMessage(
        icon: Icons.cloud_off_rounded,
        message: 'Não foi possível carregar o seu resumo.',
        actionKey: const Key('dashboard-retry'),
        actionLabel: 'Tentar de novo',
        onAction: () => ref.invalidate(ordersProvider),
      ),
      data: (list) {
        if (list.isEmpty) {
          return _DashboardMessage(
            icon: Icons.shopping_bag_outlined,
            message: 'Ainda não fez pedidos. Escolha uma loja e faça o primeiro!',
            actionKey: const Key('dashboard-browse'),
            actionLabel: 'Ver lojas',
            onAction: () => context.go(AppRoutes.home),
          );
        }

        return _CustomerSummary(stats: OrderStats.from(list), capped: list.length >= 50);
      },
    );
  }
}

class _CustomerSummary extends StatelessWidget {
  const _CustomerSummary({required this.stats, required this.capped});

  final OrderStats stats;
  final bool capped;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      key: const Key('customer-dashboard'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('O meu resumo', style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatTile(
                tileKey: const Key('stat-orders'),
                icon: Icons.receipt_long_rounded,
                value: '${stats.total}',
                label: 'Pedidos feitos',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTile(
                tileKey: const Key('stat-delivered'),
                icon: Icons.check_circle_rounded,
                color: AppColors.success,
                value: '${stats.delivered}',
                label: 'Entregues',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatTile(
                tileKey: const Key('stat-active'),
                icon: Icons.delivery_dining_rounded,
                color: AppColors.warning,
                value: '${stats.active}',
                label: 'Em curso',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTile(
                tileKey: const Key('stat-spent'),
                icon: Icons.payments_rounded,
                value: formatMoney(stats.spentMinor, currency: stats.currency),
                label: 'Total gasto',
              ),
            ),
          ],
        ),
        if (stats.favoriteStore != null) ...[
          const SizedBox(height: 10),
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              key: const Key('stat-favorite'),
              leading: const Icon(Icons.favorite_rounded, color: AppColors.wine),
              title: Text(stats.favoriteStore!),
              subtitle: Text(
                'A sua loja preferida · ${stats.favoriteCount} '
                '${stats.favoriteCount == 1 ? 'pedido' : 'pedidos'}',
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(child: Text('Pedidos recentes', style: theme.textTheme.titleMedium)),
            TextButton(
              key: const Key('dashboard-all-orders'),
              onPressed: () => context.go(AppRoutes.orders),
              child: const Text('Ver todos'),
            ),
          ],
        ),
        for (final order in stats.recent) _RecentOrderTile(order: order),
        if (capped)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Resumo dos 50 pedidos mais recentes.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

class _RecentOrderTile extends StatelessWidget {
  const _RecentOrderTile({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = order.status == 'completed';
    final bad = order.status == 'cancelled' || order.status == 'rejected';
    final color = done
        ? AppColors.success
        : bad
        ? theme.colorScheme.error
        : theme.colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          key: Key('account-order-${order.id}'),
          onTap: () => context.push('${AppRoutes.orders}/${order.id}'),
          leading: CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.14),
            child: Icon(
              done
                  ? Icons.check_rounded
                  : bad
                  ? Icons.close_rounded
                  : Icons.delivery_dining_rounded,
              color: color,
            ),
          ),
          title: Text(order.storeName ?? order.number),
          subtitle: Text('${order.number} · ${formatDateTime(order.placedAt)}'),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatMoney(order.totalMinor, currency: order.currency),
                style: theme.textTheme.labelLarge,
              ),
              Text(
                orderStatusLabel(order.status),
                style: theme.textTheme.labelSmall?.copyWith(color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "O meu resumo" for the courier: what was earned and delivered.
class CourierDashboard extends ConsumerWidget {
  const CourierDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final earnings = ref.watch(courierEarningsProvider);

    return earnings.when(
      loading: () => const _DashboardSkeleton(),
      error: (_, _) => _DashboardMessage(
        icon: Icons.cloud_off_rounded,
        message: 'Não foi possível carregar os seus ganhos.',
        actionKey: const Key('dashboard-retry'),
        actionLabel: 'Tentar de novo',
        onAction: () => ref.invalidate(courierEarningsProvider),
      ),
      data: (data) => _CourierSummary(earnings: data),
    );
  }
}

class _CourierSummary extends StatelessWidget {
  const _CourierSummary({required this.earnings});

  final Earnings earnings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = toMaputo(DateTime.now());
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final weekDeliveries = earnings.days.fold(0, (sum, d) => sum + d.deliveries);
    final todayDeliveries = earnings.days
        .where((d) => d.date == today)
        .fold(0, (sum, d) => sum + d.deliveries);

    return Column(
      key: const Key('courier-dashboard'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('O meu resumo', style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatTile(
                tileKey: const Key('stat-today'),
                icon: Icons.today_rounded,
                value: formatMoney(earnings.todayMinor, currency: earnings.currency),
                label: 'Ganhos hoje',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTile(
                tileKey: const Key('stat-week'),
                icon: Icons.date_range_rounded,
                value: formatMoney(earnings.weekMinor, currency: earnings.currency),
                label: 'Ganhos na semana',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatTile(
                tileKey: const Key('stat-deliveries-today'),
                icon: Icons.delivery_dining_rounded,
                color: AppColors.warning,
                value: '$todayDeliveries',
                label: 'Entregas hoje',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTile(
                tileKey: const Key('stat-deliveries-week'),
                icon: Icons.check_circle_rounded,
                color: AppColors.success,
                value: '$weekDeliveries',
                label: 'Entregas na semana',
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('dashboard-earnings'),
            onPressed: () => context.go(AppRoutes.earnings),
            icon: const Icon(Icons.payments_outlined),
            label: const Text('Ver todos os ganhos'),
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.tileKey,
    required this.icon,
    required this.value,
    required this.label,
    this.color,
  });

  final Key tileKey;
  final IconData icon;
  final String value;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = color ?? theme.colorScheme.primary;

    return Card(
      key: tileKey,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: tint, size: 20),
            ),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Grey blocks where the numbers will be, so the screen does not jump.
class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHigh;

    Widget block() => Expanded(
      child: Container(
        height: 96,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(18)),
      ),
    );

    return Column(
      key: const Key('dashboard-loading'),
      children: [
        Row(children: [block(), const SizedBox(width: 10), block()]),
        const SizedBox(height: 10),
        Row(children: [block(), const SizedBox(width: 10), block()]),
      ],
    );
  }
}

class _DashboardMessage extends StatelessWidget {
  const _DashboardMessage({
    required this.icon,
    required this.message,
    required this.actionKey,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String message;
  final Key actionKey;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      key: const Key('dashboard-message'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Icon(icon, size: 36, color: theme.colorScheme.primary),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 8),
            FilledButton.tonal(
              key: actionKey,
              onPressed: onAction,
              child: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}
