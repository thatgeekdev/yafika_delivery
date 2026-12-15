import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/dates.dart';
import '../../../core/format/money.dart';
import '../../../core/router/app_router.dart';
import '../../../core/widgets/async_views.dart';
import '../data/order_models.dart';
import 'order_providers.dart';

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    _refresh = Timer.periodic(orderRefreshInterval, (_) {
      final orders = ref.read(ordersProvider).valueOrNull;
      // Only keep asking while something is still moving.
      if (orders != null && orders.any((o) => o.isActive)) {
        ref.invalidate(ordersProvider);
      }
    });
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final orders = ref.watch(ordersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Os meus pedidos')),
      body: orders.when(
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () => ref.invalidate(ordersProvider),
        ),
        data: (list) => list.isEmpty
            ? const EmptyView(
                message: 'Ainda não fez nenhum pedido.',
                icon: Icons.receipt_long_outlined,
              )
            : RefreshIndicator(
                onRefresh: () => ref.refresh(ordersProvider.future),
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => _OrderCard(order: list[i]),
                ),
              ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: ListTile(
        key: Key('order-${order.id}'),
        onTap: () => context.push('${AppRoutes.orders}/${order.id}'),
        title: Text(order.storeName ?? order.number),
        subtitle: Text(
          '${order.number} · ${formatDateTime(order.placedAt)}\n'
          '${orderStatusLabel(order.status)}',
        ),
        isThreeLine: true,
        trailing: Text(
          formatMoney(order.totalMinor, currency: order.currency),
          style: theme.textTheme.titleSmall,
        ),
      ),
    );
  }
}
