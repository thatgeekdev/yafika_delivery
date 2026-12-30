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
import '../../../core/widgets/theme_mode_widgets.dart';
import '../data/catalog_models.dart';
import 'catalog_providers.dart';

/// Customer home: search and browse the stores of the city, open ones first.
class StoreListScreen extends ConsumerStatefulWidget {
  const StoreListScreen({super.key});

  @override
  ConsumerState<StoreListScreen> createState() => _StoreListScreenState();
}

class _StoreListScreenState extends ConsumerState<StoreListScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  String? _category;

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

    final slivers = stores.when<List<Widget>>(
      // Keep showing the previous list while a new search loads.
      skipLoadingOnReload: true,
      loading: () => const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      ],
      error: (error, _) => [
        SliverFillRemaining(
          hasScrollBody: false,
          child: ErrorView(
            error: error,
            onRetry: () => ref.invalidate(storesProvider),
          ),
        ),
      ],
      data: (page) => _content(page.stores, filter),
    );

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(storesProvider.future),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _header(context, signedIn)),
            ...slivers,
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, bool signedIn) {
    final theme = Theme.of(context);

    return BrandHeader(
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
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Fast. Reliable. Delivered.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              const ThemeModeButton(color: Colors.white),
              if (signedIn)
                IconButton.filledTonal(
                  key: const Key('open-account'),
                  tooltip: 'A minha conta',
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.18),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.person_outline),
                  onPressed: () => context.go(AppRoutes.account),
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
            style: theme.textTheme.headlineMedium?.copyWith(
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
            style: const TextStyle(color: AppColors.text),
            decoration: const InputDecoration(
              hintText: 'Procurar lojas',
              hintStyle: TextStyle(color: AppColors.textMuted),
              prefixIcon: Icon(Icons.search, color: AppColors.textMuted),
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
    );
  }

  List<Widget> _content(List<Store> all, StoreFilter filter) {
    if (all.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyView(
            message: filter.query.isEmpty && !filter.openNow
                ? 'Ainda não há lojas disponíveis.'
                : 'Nenhuma loja encontrada.',
            icon: Icons.storefront_outlined,
          ),
        ),
      ];
    }

    final categories = <String>{for (final s in all) ...s.categories}.toList()
      ..sort();
    final selected = categories.contains(_category) ? _category : null;
    final shown = selected == null
        ? all
        : all.where((s) => s.categories.contains(selected)).toList();

    final open = shown.where((s) => s.isOpen && !s.isPaused).toList();
    final closed = shown.where((s) => !(s.isOpen && !s.isPaused)).toList();

    return [
      SliverToBoxAdapter(child: _OpenSummary(openCount: open.length)),
      if (categories.isNotEmpty)
        SliverToBoxAdapter(
          child: SizedBox(
            height: 98,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _CategoryButton(
                  label: 'Todas',
                  icon: Icons.apps_rounded,
                  selected: selected == null,
                  onTap: () => setState(() => _category = null),
                ),
                for (final name in categories)
                  _CategoryButton(
                    label: name,
                    icon: _categoryIcon(name),
                    selected: selected == name,
                    onTap: () => setState(() => _category = name),
                  ),
              ],
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: FilterChip(
              key: const Key('filter-open'),
              // One icon only: the clock when off, a check when on (the
              // chip's own check mark would sit next to the clock).
              avatar: Icon(
                filter.openNow ? Icons.check_circle_rounded : Icons.schedule_rounded,
                size: 18,
              ),
              showCheckmark: false,
              label: const Text('Abertas agora'),
              selected: filter.openNow,
              onSelected: (value) => ref
                  .read(storeFilterProvider.notifier)
                  .update((f) => f.copyWith(openNow: value)),
            ),
          ),
        ),
      ),
      if (open.isNotEmpty) ...[
        const SliverToBoxAdapter(
          child: _SectionTitle(title: 'Lojas abertas'),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 184,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              itemCount: open.length,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (context, index) =>
                  _OpenStoreCard(store: open[index]),
            ),
          ),
        ),
      ],
      if (closed.isNotEmpty) ...[
        const SliverToBoxAdapter(
          child: _SectionTitle(
            title: 'Fechadas de momento',
            subtitle: 'Pode ver o menu, mas ainda não aceitam pedidos.',
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          sliver: SliverList.separated(
            itemCount: closed.length,
            separatorBuilder: (_, _) => const SizedBox(height: 14),
            itemBuilder: (context, index) => Opacity(
              opacity: 0.72,
              child: StoreCard(store: closed[index]),
            ),
          ),
        ),
      ],
      const SliverToBoxAdapter(child: SizedBox(height: 28)),
    ];
  }
}

IconData _categoryIcon(String name) {
  final n = name.toLowerCase();

  if (n.contains('pizza')) return Icons.local_pizza_outlined;
  if (n.contains('pad') || n.contains('pão') || n.contains('pao')) {
    return Icons.bakery_dining_outlined;
  }
  if (n.contains('super') || n.contains('mercado') || n.contains('mercearia')) {
    return Icons.shopping_basket_outlined;
  }
  if (n.contains('farm')) return Icons.local_pharmacy_outlined;
  if (n.contains('restaur') || n.contains('comida') || n.contains('refei')) {
    return Icons.restaurant_outlined;
  }
  if (n.contains('café') || n.contains('cafe') || n.contains('bebida')) {
    return Icons.local_cafe_outlined;
  }

  return Icons.storefront_outlined;
}

/// "N lojas abertas agora": a quick answer to "can I order now?".
class _OpenSummary extends StatelessWidget {
  const _OpenSummary({required this.openCount});

  final int openCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = openCount == 0
        ? 'Neste momento as lojas estão fechadas.'
        : openCount == 1
        ? '1 loja aberta agora'
        : '$openCount lojas abertas agora';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: openCount == 0
                  ? theme.colorScheme.outline
                  : AppColors.success,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                subtitle!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryButton extends StatelessWidget {
  const _CategoryButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          width: 74,
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.wine
                      : Theme.of(context).colorScheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: selected
                        ? AppColors.wine
                        : Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: Icon(
                  icon,
                  color: selected
                      ? Colors.white
                      : Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Card of an open store in the horizontal carousel.
class _OpenStoreCard extends StatelessWidget {
  const _OpenStoreCard({required this.store});

  final Store store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SizedBox(
      width: 244,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: AppColors.softShadow,
        ),
        child: Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key('store-${store.id}'),
            onTap: () => context.push('/lojas/${store.id}'),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      StoreLogo(url: store.logoUrl, size: 58),
                      const Spacer(),
                      const StatusPill(label: 'Aberta', color: AppColors.success),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    store.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                  Text(
                    store.categories.isEmpty
                        ? ' '
                        : store.categories.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      RatingBadge(
                        average: store.ratingAverage,
                        count: store.ratingCount,
                      ),
                      const Spacer(),
                      Text(
                        'Ver menu',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: AppColors.wine,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: AppColors.wine,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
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
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Theme.of(context).colorScheme.primaryContainer,
            Theme.of(context).colorScheme.secondaryContainer,
          ],
        ),
      ),
      child: Icon(
        Icons.storefront_rounded,
        color: Theme.of(context).colorScheme.primary,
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
              filterQuality: FilterQuality.low,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => placeholder,
              loadingBuilder: (context, child, progress) =>
                  progress == null ? child : placeholder,
            ),
    );
  }
}
