import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/network_providers.dart';
import 'catalog_models.dart';

/// Public catalogue endpoints (no session needed).
class CatalogRepository {
  CatalogRepository(this._api);

  final ApiClient _api;

  Future<StorePage> stores({
    String? query,
    bool openNow = false,
    int page = 1,
    int perPage = 50,
  }) async {
    final response = await _api.get(
      '/stores',
      query: {
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
        if (openNow) 'open_now': 1,
        'page': page,
        'per_page': perPage,
      },
    );

    final data = response.data;
    final items = data is List ? data : const [];

    return StorePage(
      stores: [
        for (final item in items)
          if (item is Map)
            Store.fromJson(item.map((k, v) => MapEntry(k.toString(), v))),
      ],
      page: (response.meta['page'] as num?)?.toInt() ?? page,
      perPage: (response.meta['per_page'] as num?)?.toInt() ?? perPage,
      total: (response.meta['total'] as num?)?.toInt() ?? items.length,
    );
  }

  Future<Store> store(int id) async {
    final response = await _api.get('/stores/$id');
    return Store.fromJson(response.dataAsMap);
  }

  Future<Menu> menu(int storeId) async {
    final response = await _api.get('/stores/$storeId/menu');
    return Menu.fromJson(response.dataAsMap);
  }
}

final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => CatalogRepository(ref.watch(apiClientProvider)),
);
