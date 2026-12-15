import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/widgets/async_views.dart';
import '../../../core/widgets/rating_badge.dart';
import '../data/catalog_models.dart';
import 'catalog_providers.dart';

/// Customer home: search and browse the stores of the city.
class StoreListScreen extends ConsumerStatefulWidget {
  const StoreListScreen({super.key});

  @override
  ConsumerState<StoreListScreen> createState() => _StoreListScreenState();
}

class _StoreListScreenState extends ConsumerState<StoreListScreen> {
  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      ref.read(storeFilterProvider.notifier).update(
        (f) => f.copyWith(query: value.trim()),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(storeFilterProvider);
    final stores = ref.watch(storesProvider);
    final signedIn = ref.watch(sessionControllerProvider) is SignedIn;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Yafika'),
        actions: [
          if (signedIn)
            IconButton(
              key: const Key('open-account'),
              tooltip: 'A minha conta',
              icon: const Icon(Icons.person_outline),
              onPressed: () => context.push(AppRoutes.account),
            )
          else
            TextButton(
              key: const Key('open-login'),
              onPressed: () => context.push(AppRoutes.login),
              child: const Text('Entrar'),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              key: const Key('store-search'),
              controller: _search,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Procurar lojas',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: FilterChip(
                key: const Key('filter-open'),
                label: const Text('Abertas agora'),
                selected: filter.openNow,
                onSelected: (value) => ref
                    .read(storeFilterProvider.notifier)
                    .update((f) => f.copyWith(openNow: value)),
              ),
            ),
          ),
          Expanded(
            child: stores.when(
              // Keep showing the previous list while a new search loads.
              skipLoadingOnReload: true,
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => ErrorView(
                error: error,
                onRetry: () => ref.invalidate(storesProvider),
              ),
              data: (page) {
                if (page.stores.isEmpty) {
                  return EmptyView(
                    message: filter.query.isEmpty && !filter.openNow
                        ? 'Ainda não há lojas disponíveis.'
                        : 'Nenhuma loja encontrada.',
                    icon: Icons.storefront_outlined,
                  );
                }

                return RefreshIndicator(
                  onRefresh: () => ref.refresh(storesProvider.future),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: page.stores.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) =>
                        StoreCard(store: page.stores[index]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class StoreCard extends StatelessWidget {
  const StoreCard({super.key, required this.store});

  final Store store;

  String get statusLabel => store.isPaused
      ? 'Pausada'
      : store.isOpen
      ? 'Aberta'
      : 'Fechada';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('store-${store.id}'),
        onTap: () => context.push('/lojas/${store.id}'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              StoreLogo(url: store.logoUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      store.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (store.categories.isNotEmpty)
                      Text(
                        store.categories.join(' · '),
                        style: theme.textTheme.bodySmall,
                      ),
                    const SizedBox(height: 2),
                    RatingBadge(average: store.ratingAverage, count: store.ratingCount),
                    const SizedBox(height: 6),
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(statusLabel),
                      avatar: Icon(
                        Icons.circle,
                        size: 10,
                        color: store.acceptingOrders
                            ? Colors.green
                            : theme.colorScheme.outline,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class StoreLogo extends StatelessWidget {
  const StoreLogo({super.key, required this.url, this.size = 64});

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Icon(Icons.storefront_outlined),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: url == null
          ? placeholder
          : Image.network(
              url!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              cacheWidth: (size * 2).round(),
              errorBuilder: (_, _, _) => placeholder,
              loadingBuilder: (context, child, progress) =>
                  progress == null ? child : placeholder,
            ),
    );
  }
}
