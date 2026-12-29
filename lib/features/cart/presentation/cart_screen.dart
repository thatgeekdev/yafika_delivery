import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/money.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/async_views.dart';
import '../domain/cart.dart';
import 'cart_controller.dart';

class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(cartProvider);
    final cart = state.cart;

    return Scaffold(
      appBar: AppBar(title: Text(cart.storeName ?? 'Carrinho')),
      body: !state.loaded
          ? const Center(child: CircularProgressIndicator())
          : cart.isEmpty
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const EmptyView(
                  message: 'O carrinho está vazio.',
                  icon: Icons.shopping_bag_outlined,
                ),
                FilledButton.icon(
                  key: const Key('cart-browse'),
                  onPressed: () => context.go(AppRoutes.home),
                  icon: const Icon(Icons.storefront_rounded),
                  label: const Text('Ver lojas'),
                ),
              ],
            )
          : Column(
              children: [
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: cart.lines.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) =>
                        _LineTile(line: cart.lines[index]),
                  ),
                ),
                _Footer(cart: cart),
              ],
            ),
    );
  }
}

class _LineTile extends ConsumerWidget {
  const _LineTile({required this.line});

  final CartLine line;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(cartProvider.notifier);
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
        child: Column(
          key: Key('line-${line.key}'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
        Row(
          children: [
            Expanded(
              child: Text(line.name, style: theme.textTheme.titleMedium),
            ),
            Text(formatMoney(line.totalMinor, currency: line.currency)),
          ],
        ),
        if (line.optionNames.isNotEmpty)
          Text(line.optionNames.join(', '), style: theme.textTheme.bodySmall),
        if (line.note.isNotEmpty)
          Text('Nota: ${line.note}', style: theme.textTheme.bodySmall),
        Row(
          children: [
            IconButton(
              key: Key('minus-${line.key}'),
              tooltip: 'Menos',
              onPressed: () => controller.setQuantity(line.key, line.quantity - 1),
              icon: const Icon(Icons.remove_circle_outline),
            ),
            Text('${line.quantity}', key: Key('qty-${line.key}')),
            IconButton(
              key: Key('plus-${line.key}'),
              tooltip: 'Mais',
              onPressed: line.quantity < Cart.maxQuantity
                  ? () => controller.setQuantity(line.key, line.quantity + 1)
                  : null,
              icon: const Icon(Icons.add_circle_outline),
            ),
            const Spacer(),
            TextButton(
              key: Key('remove-${line.key}'),
              onPressed: () => controller.remove(line.key),
              child: const Text('Remover'),
            ),
          ],
        ),
          ],
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.cart});

  final Cart cart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: AppColors.wine.withValues(alpha: 0.10),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Subtotal (indicativo)'),
                Text(
                  formatMoney(cart.subtotalMinor, currency: cart.currency),
                  key: const Key('cart-subtotal'),
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'A entrega e o total final aparecem no passo seguinte.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('cart-continue'),
              onPressed: () => context.push(AppRoutes.checkout),
              child: const Text('Continuar'),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

/// "Ver carrinho" bar shown over the store menu.
class CartBar extends ConsumerWidget {
  const CartBar({super.key, required this.storeId});

  final int storeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider).cart;
    if (cart.isEmpty || !cart.belongsTo(storeId)) return const SizedBox.shrink();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FilledButton(
          key: const Key('open-cart'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(60),
            padding: const EdgeInsets.symmetric(horizontal: 22),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
          ),
          onPressed: () => context.go(AppRoutes.cart),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Ver carrinho (${cart.itemCount})'),
              Text(formatMoney(cart.subtotalMinor, currency: cart.currency)),
            ],
          ),
        ),
      ),
    );
  }
}
