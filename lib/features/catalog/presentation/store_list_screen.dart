import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/async_views.dart';
import '../../../core/widgets/brand_widgets.dart';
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
      body: Column(
        children: [
          BrandHeader(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const BrandMark(size: 40, onDark: true),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Beira',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(color: Colors.white),
                          ),
                          Text(
                            'Fast. Reliable. Delivered.',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                    if (signedIn)
                      IconButton.filledTonal(
                        key: const Key('open-account'),
                        tooltip: 'A minha conta',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.18),
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.person_outline),
                        onPressed: () => context.push(AppRoutes.account),
                      )
                    else
                      TextButton(
                        key: const Key('open-login'),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: Colors.white.withValues(alpha: 0.18),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                        ),
                        onPressed: () => context.push(AppRoutes.login),
                        child: const Text('Entrar'),
                      ),
                  ],
                ),
                const SizedBox(height: 22),
                Text(
                  'O que vai pedir\nhoje?',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('store-search'),
                  controller: _search,
                  onChanged: _onSearchChanged,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    hintText: 'Procurar lojas',
                    prefixIcon: Icon(Icons.search),
                    fillColor: Colors.white,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(16)),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(16)),
                      borderSide: BorderSide(color: AppColors.gold, width: 2),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: FilterChip(
                key: const Key('filter-open'),
                avatar: const Icon(Icons.schedule_rounded, size: 18),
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
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    itemCount: page.stores.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 14),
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

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.softShadow,
      ),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('store-${store.id}'),
          onTap: () => context.push('/lojas/${store.id}'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                StoreLogo(url: store.logoUrl, size: 76),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(store.name, style: theme.textTheme.titleMedium),
                      if (store.categories.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            store.categories.join(' · '),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          StatusPill(
                            label: statusLabel,
                            color: store.acceptingOrders
                                ? AppColors.success
                                : theme.colorScheme.outline,
                          ),
                          const SizedBox(width: 10),
                          RatingBadge(
                            average: store.ratingAverage,
                            count: store.ratingCount,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: theme.colorScheme.outline,
                ),
              ],
            ),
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
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.wineSoft, Color(0xFFEBD3D8)],
        ),
      ),
      child: Icon(
        Icons.storefront_rounded,
        color: AppColors.wine,
        size: size * 0.42,
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.24),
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
