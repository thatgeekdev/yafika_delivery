import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/money.dart';
import '../../../core/widgets/async_views.dart';
import '../../../core/widgets/rating_badge.dart';
import '../../cart/presentation/cart_controller.dart';
import '../../cart/presentation/cart_screen.dart';
import '../domain/product_selection.dart';
import '../data/catalog_models.dart';
import 'catalog_providers.dart';
import 'product_sheet.dart';
import 'store_list_screen.dart';

/// One store: header and menu by sections.
class StoreScreen extends ConsumerWidget {
  const StoreScreen({super.key, required this.storeId});

  final int storeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(storeProvider(storeId));
    final menu = ref.watch(menuProvider(storeId));

    return Scaffold(
      appBar: AppBar(title: Text(store.valueOrNull?.name ?? 'Loja')),
      bottomNavigationBar: CartBar(storeId: storeId),
      body: store.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorView(
          error: error,
          onRetry: () {
            ref.invalidate(storeProvider(storeId));
            ref.invalidate(menuProvider(storeId));
          },
        ),
        data: (s) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(menuProvider(storeId));
            await ref.read(menuProvider(storeId).future);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _Header(store: s),
              const SizedBox(height: 16),
              ...menu.when(
                loading: () => const [
                  Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                ],
                error: (error, _) => [
                  SizedBox(
                    height: 240,
                    child: ErrorView(
                      error: error,
                      onRetry: () => ref.invalidate(menuProvider(storeId)),
                    ),
                  ),
                ],
                data: (m) => m.sections.isEmpty
                    ? const [
                        SizedBox(
                          height: 240,
                          child: EmptyView(
                            message: 'Esta loja ainda não tem produtos.',
                          ),
                        ),
                      ]
                    : [
                        for (final section in m.sections)
                          ..._section(context, ref, s, section),
                      ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _section(
    BuildContext context,
    WidgetRef ref,
    Store store,
    MenuSection section,
  ) {
    return [
      if (section.name != null)
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Text(
            section.name!,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      for (final product in section.products)
        ProductTile(
          product: product,
          onTap: () => showProductSheet(
            context,
            store: store,
            product: product,
            // Only stores that take orders can be ordered from.
            onAdd: store.acceptingOrders
                ? (selection) => addToCart(context, ref, store, selection)
                : null,
          ),
        ),
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.store});

  final Store store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            StoreLogo(url: store.logoUrl, size: 72),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    store.name,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (store.addressLine != null) Text(store.addressLine!),
                  const SizedBox(height: 2),
                  RatingBadge(average: store.ratingAverage, count: store.ratingCount),
                ],
              ),
            ),
          ],
        ),
        if (store.description != null) ...[
          const SizedBox(height: 8),
          Text(store.description!),
        ],
        if (!store.acceptingOrders) ...[
          const SizedBox(height: 12),
          Container(
            key: const Key('store-closed-banner'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              store.isPaused
                  ? 'Esta loja pausou os pedidos por agora. Pode ver o menu.'
                  : 'Esta loja está fechada de momento. Pode ver o menu.',
            ),
          ),
        ],
      ],
    );
  }
}

class ProductTile extends StatelessWidget {
  const ProductTile({super.key, required this.product, required this.onTap});

  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final available = product.isAvailable;

    return Opacity(
      opacity: available ? 1 : 0.5,
      child: ListTile(
        key: Key('product-${product.id}'),
        contentPadding: EdgeInsets.zero,
        enabled: available,
        onTap: available ? onTap : null,
        title: Text(product.name),
        subtitle: product.description == null
            ? null
            : Text(
                product.description!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
        trailing: Text(
          available
              ? formatMoney(product.priceMinor, currency: product.currency)
              : 'Esgotado',
          style: theme.textTheme.titleSmall,
        ),
      ),
    );
  }
}

/// Adds to the cart; if the cart has another store's items, asks first.
Future<void> addToCart(
  BuildContext context,
  WidgetRef ref,
  Store store,
  ProductSelection selection,
) async {
  final cart = ref.read(cartProvider.notifier);
  final messenger = ScaffoldMessenger.of(context);

  switch (cart.add(store, selection)) {
    case AddResult.added:
      messenger.showSnackBar(
        const SnackBar(content: Text('Adicionado ao carrinho.')),
      );
    case AddResult.full:
      messenger.showSnackBar(
        const SnackBar(content: Text('O carrinho está cheio.')),
      );
    case AddResult.differentStore:
      final previous = ref.read(cartProvider).cart.storeName ?? 'outra loja';
      final replace = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Começar um novo carrinho?'),
          content: Text(
            'O carrinho tem produtos de $previous. Só pode pedir de uma loja de cada vez.',
          ),
          actions: [
            TextButton(
              key: const Key('keep-cart'),
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Manter'),
            ),
            FilledButton(
              key: const Key('replace-cart'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Novo carrinho'),
            ),
          ],
        ),
      );
      if (replace == true) {
        cart.replaceWith(store, selection);
        messenger.showSnackBar(
          const SnackBar(content: Text('Adicionado ao novo carrinho.')),
        );
      }
  }
}
