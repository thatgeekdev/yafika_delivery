import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/dates.dart';
import '../../../core/format/money.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/async_views.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../courier/presentation/courier_providers.dart' show mapLauncherProvider, phoneLauncherProvider;
import '../data/order_models.dart';
import '../data/order_repository.dart';
import 'order_feedback.dart';
import 'order_providers.dart';
import 'payment_section.dart';

class OrderDetailScreen extends ConsumerStatefulWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final int orderId;

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  Timer? _refresh;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    _refresh = Timer.periodic(orderRefreshInterval, (_) {
      final order = ref.read(orderProvider(widget.orderId)).valueOrNull;
      if (order != null && order.isActive) {
        ref.invalidate(orderProvider(widget.orderId));
        ref.invalidate(orderDeliveryProvider(widget.orderId));
      }
    });
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  Future<void> _cancel() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _CancelDialog(),
    );
    if (reason == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _cancelling = true);

    try {
      await ref.read(orderRepositoryProvider).cancel(widget.orderId, reason);
      ref.invalidate(orderProvider(widget.orderId));
      ref.invalidate(ordersProvider);
      messenger.showSnackBar(const SnackBar(content: Text('Pedido cancelado.')));
    } on ApiException catch (e) {
      // Typically: the store accepted in the meantime.
      ref.invalidate(orderProvider(widget.orderId));
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = ref.watch(orderProvider(widget.orderId));

    return Scaffold(
      appBar: AppBar(
        title: Text(order.valueOrNull?.number ?? 'Pedido'),
        // Right after placing an order there is nothing to go back to.
        leading: context.canPop()
            ? null
            : IconButton(
                key: const Key('order-back'),
                tooltip: 'Os meus pedidos',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.go(AppRoutes.orders),
              ),
      ),
      body: order.when(
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () => ref.invalidate(orderProvider(widget.orderId)),
        ),
        data: (o) => RefreshIndicator(
          onRefresh: () => ref.refresh(orderProvider(widget.orderId).future),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _StatusHeader(order: o),
              const SizedBox(height: 16),
              if (o.isDirectPayment && o.paymentSplit != null && o.status != 'cancelled' && o.status != 'rejected') ...[
                PaymentSection(order: o),
                const SizedBox(height: 16),
              ],
              _DeliverySection(orderId: o.id),
              _Timeline(order: o),
              const SizedBox(height: 24),
              _Summary(order: o),
              if (o.status == 'completed') ...[
                const SizedBox(height: 16),
                RatingSection(orderId: o.id),
              ],
              // Cancelled and rejected orders can have problems too (a charge, say).
              if (!o.canCancel) ...[
                const SizedBox(height: 16),
                HelpSection(orderId: o.id),
              ],
              if (o.canCancel) ...[
                const SizedBox(height: 24),
                OutlinedButton(
                  key: const Key('cancel-order'),
                  onPressed: _cancelling ? null : _cancel,
                  child: const Text('Cancelar pedido'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusHeader extends StatelessWidget {
  const _StatusHeader({required this.order});

  final Order order;

  IconData get _icon => switch (order.status) {
    'completed' => Icons.check_circle_rounded,
    'cancelled' || 'rejected' => Icons.cancel_rounded,
    'preparing' || 'accepted' => Icons.soup_kitchen_rounded,
    'ready_for_pickup' => Icons.shopping_bag_rounded,
    _ => Icons.hourglass_top_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bad = order.status == 'cancelled' || order.status == 'rejected';
    final onColor = bad ? scheme.onErrorContainer : Colors.white;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: bad ? null : AppColors.brandGradient,
        color: bad ? scheme.errorContainer : null,
        borderRadius: BorderRadius.circular(22),
        boxShadow: bad ? null : AppColors.softShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: onColor.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(_icon, color: onColor, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  orderStatusLabel(order.status),
                  key: const Key('order-status'),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: onColor,
                  ),
                ),
                if (order.storeName != null)
                  Text(
                    order.storeName!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: onColor.withValues(alpha: 0.85),
                    ),
                  ),
                if (order.estimatedPrepMinutes != null && order.isActive)
                  Text(
                    'Preparação estimada: ${order.estimatedPrepMinutes} min',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: onColor.withValues(alpha: 0.85),
                    ),
                  ),
                if (paymentHint(order) case final hint?)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      hint,
                      key: const Key('payment-hint'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: bad ? onColor : AppColors.gold,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Courier, position and confirmation code while the delivery is in progress.
class _DeliverySection extends ConsumerWidget {
  const _DeliverySection({required this.orderId});

  final int orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final delivery = ref.watch(orderDeliveryProvider(orderId)).valueOrNull;
    if (delivery == null || !delivery.hasCourier) return const SizedBox.shrink();

    final theme = Theme.of(context);

    return Card(
      key: const Key('delivery-section'),
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('O seu entregador', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Row(
              children: [
                UserAvatar(
                  key: const Key('courier-avatar'),
                  name: delivery.courierName!,
                  avatarUrl: delivery.courierAvatarUrl,
                  radius: 26,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        delivery.courierName!,
                        key: const Key('courier-name'),
                        style: theme.textTheme.titleLarge,
                      ),
                      Text(
                        [
                          vehicleLabel(delivery.vehicle),
                          if (delivery.plate != null && delivery.plate!.isNotEmpty) delivery.plate!,
                        ].join(' · '),
                        key: const Key('courier-vehicle'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              children: [
                if (delivery.courierPhone != null)
                  TextButton.icon(
                    key: const Key('courier-call'),
                    icon: const Icon(Icons.call_outlined),
                    label: const Text('Ligar'),
                    onPressed: () =>
                        ref.read(phoneLauncherProvider).call(delivery.courierPhone!),
                  ),
                if (delivery.hasPosition)
                  TextButton.icon(
                    key: const Key('courier-map'),
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Ver no mapa'),
                    onPressed: () => ref
                        .read(mapLauncherProvider)
                        .open(delivery.latitude!, delivery.longitude!),
                  ),
              ],
            ),
            if (delivery.code != null) ...[
              const Divider(),
              Text(
                'Código de entrega',
                style: theme.textTheme.labelLarge,
              ),
              Text(
                delivery.code!,
                key: const Key('delivery-code-value'),
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 8,
                ),
              ),
              const Text(
                'Diga este código ao entregador só quando receber o seu pedido.',
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Estado do pedido', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final entry in order.timeline.reversed)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: const Icon(Icons.check_circle_outline),
            title: Text(orderStatusLabel(entry.status)),
            subtitle: Text(
              [
                formatDateTime(entry.at),
                if (entry.reason != null && entry.reason!.isNotEmpty) entry.reason!,
              ].join(' · '),
            ),
          ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget row(String label, int minor, {bool bold = false}) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label),
        Text(
          formatMoney(minor, currency: order.currency),
          style: bold
              ? theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)
              : null,
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Resumo', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final item in order.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${item.quantity}× ${item.name}'
                    '${item.optionNames.isEmpty ? '' : ' (${item.optionNames.join(', ')})'}',
                  ),
                ),
                Text(formatMoney(item.lineTotalMinor, currency: order.currency)),
              ],
            ),
          ),
        const Divider(),
        row('Produtos', order.itemsSubtotalMinor),
        row('Entrega', order.deliveryFeeMinor),
        const SizedBox(height: 4),
        row('Total', order.totalMinor, bold: true),
        const SizedBox(height: 12),
        Text(
          order.isDirectPayment
              ? 'Pagamento: produtos à loja (M-Pesa) e entrega ao entregador (numerário)'
              : 'Pagamento: numerário na entrega',
        ),
        if (order.referencePoint != null)
          Text('Entrega em: ${order.neighborhood ?? ''} · ${order.referencePoint}'),
        if (order.notes != null) Text('Nota: ${order.notes}'),
      ],
    );
  }
}

class _CancelDialog extends StatefulWidget {
  const _CancelDialog();

  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Cancelar pedido?'),
      content: TextField(
        key: const Key('cancel-reason'),
        controller: _reason,
        maxLength: 300,
        decoration: InputDecoration(
          labelText: 'Motivo',
          errorText: _error,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Voltar'),
        ),
        FilledButton(
          key: const Key('cancel-confirm'),
          onPressed: () {
            final text = _reason.text.trim();
            if (text.length < 3) {
              setState(() => _error = 'Escreva o motivo (pelo menos 3 letras).');
              return;
            }
            Navigator.of(context).pop(text);
          },
          child: const Text('Cancelar pedido'),
        ),
      ],
    );
  }
}
