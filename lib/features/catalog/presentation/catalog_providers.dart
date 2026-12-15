import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/catalog_models.dart';
import '../data/catalog_repository.dart';

/// What the customer typed or ticked on the store list.
class StoreFilter {
  const StoreFilter({this.query = '', this.openNow = false});

  final String query;
  final bool openNow;

  StoreFilter copyWith({String? query, bool? openNow}) =>
      StoreFilter(query: query ?? this.query, openNow: openNow ?? this.openNow);
}

final storeFilterProvider = StateProvider<StoreFilter>(
  (ref) => const StoreFilter(),
);

final storesProvider = FutureProvider.autoDispose<StorePage>((ref) {
  final filter = ref.watch(storeFilterProvider);

  return ref
      .watch(catalogRepositoryProvider)
      .stores(query: filter.query, openNow: filter.openNow);
});

final storeProvider = FutureProvider.autoDispose.family<Store, int>(
  (ref, id) => ref.watch(catalogRepositoryProvider).store(id),
);

final menuProvider = FutureProvider.autoDispose.family<Menu, int>(
  (ref, id) => ref.watch(catalogRepositoryProvider).menu(id),
);
