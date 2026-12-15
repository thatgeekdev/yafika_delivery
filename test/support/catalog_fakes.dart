import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/features/catalog/data/catalog_models.dart';
import 'package:yafika_delivery/features/catalog/data/catalog_repository.dart';

const openStore = Store(
  id: 1,
  name: 'Pizzaria Beira',
  description: 'Pizzas no forno a lenha.',
  addressLine: 'Av. Eduardo Mondlane',
  isOpen: true,
  isPaused: false,
  acceptingOrders: true,
  categories: ['Pizzas'],
);

const closedStore = Store(
  id: 2,
  name: 'Padaria Central',
  isOpen: false,
  isPaused: false,
  acceptingOrders: false,
);

const sizeGroup = OptionGroup(
  id: 1,
  name: 'Tamanho',
  minSelect: 1,
  maxSelect: 1,
  options: [
    ProductOption(id: 10, name: 'Média', priceDeltaMinor: 0, isAvailable: true),
    ProductOption(id: 11, name: 'Grande', priceDeltaMinor: 10000, isAvailable: true),
  ],
);

const pizza = Product(
  id: 100,
  name: 'Pizza Margherita',
  description: 'Tomate e mozarela.',
  priceMinor: 35000,
  currency: 'MZN',
  isAvailable: true,
  optionGroups: [sizeGroup],
);

const soldOut = Product(
  id: 101,
  name: 'Pizza Especial',
  priceMinor: 45000,
  currency: 'MZN',
  isAvailable: false,
);

const testMenu = Menu(
  storeId: 1,
  sections: [
    MenuSection(id: 5, name: 'Pizzas', products: [pizza, soldOut]),
  ],
);

class FakeCatalogRepository implements CatalogRepository {
  FakeCatalogRepository({
    this.storeList = const [openStore, closedStore],
    this.menuData = testMenu,
    this.error,
  });

  final List<Store> storeList;
  final Menu menuData;

  /// When set, every call throws it.
  ApiException? error;

  final List<({String? query, bool openNow})> storeCalls = [];

  @override
  Future<StorePage> stores({
    String? query,
    bool openNow = false,
    int page = 1,
    int perPage = 50,
  }) async {
    storeCalls.add((query: query, openNow: openNow));
    if (error != null) throw error!;

    final filtered = storeList.where((s) {
      final matches = query == null ||
          query.isEmpty ||
          s.name.toLowerCase().contains(query.toLowerCase());
      return matches && (!openNow || s.isOpen);
    }).toList();

    return StorePage(
      stores: filtered,
      page: page,
      perPage: perPage,
      total: filtered.length,
    );
  }

  @override
  Future<Store> store(int id) async {
    if (error != null) throw error!;
    return storeList.firstWhere((s) => s.id == id);
  }

  @override
  Future<Menu> menu(int storeId) async {
    if (error != null) throw error!;
    return menuData;
  }
}
