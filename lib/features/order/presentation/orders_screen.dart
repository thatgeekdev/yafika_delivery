import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/dates.dart';
import '../../../core/format/money.dart';
import '../../../core/router/app_router.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/async_views.dart';
import '../../../core/widgets/sign_in_prompt.dart';
import '../data/order_models.dart';
import 'order_providers.dart';

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  Timer? _refresh;

  /// False while another bottom-bar tab is on top: the tabs stay alive in the
  /// background, and a hidden screen must not keep polling the server.
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    _refresh = Timer.periodic(orderRefreshInterval, (_) {
      if (!_visible) return;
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
    final wasVisible = _visible;
    _visible = TickerMode.of(context);
    if (_visible && !wasVisible) {
      // Back on this tab: show what changed while it was hidden.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.invalidate(ordersProvider);
      });
    }

    // A visitor has no orders: invite them to sign in instead of asking the server.
    if (ref.watch(sessionControllerProvider) is! SignedIn) {
      return Scaffold(
        appBar: AppBar(title: const Text('Os meus pedidos')),
        body: const SignInPrompt(
          message: 'Entre para ver e acompanhar os seus pedidos.',
          icon: Icons.receipt_long_outlined,
        ),
      );
    }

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
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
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
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            order.isActive
                ? Icons.delivery_dining_rounded
                : order.status == 'completed'
                ? Icons.check_circle_rounded
                : Icons.receipt_long_rounded,
            color: order.status == 'completed'
                ? AppColors.success
                : theme.colorScheme.primary,
          ),
        ),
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
