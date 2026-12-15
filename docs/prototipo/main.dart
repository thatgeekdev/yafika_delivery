import 'package:flutter/material.dart';

void main() {
  runApp(const YafikaApp());
}

// ============================================================
// THEME
// ============================================================

class YafikaColors {
  static const wine = Color(0xFF780E22);
  static const wineDark = Color(0xFF590A19);
  static const wineSoft = Color(0xFFF7EDEF);

  static const white = Color(0xFFFFFFFF);
  static const background = Color(0xFFF7F7F7);

  static const text = Color(0xFF222222);
  static const textMuted = Color(0xFF767676);

  static const border = Color(0xFFE8E0E2);

  static const green = Color(0xFF3FAE62);
  static const orange = Color(0xFFF3A11A);
}

// ============================================================
// MODELS
// ============================================================

class Product {
  final int id;
  final String name;
  final String category;
  final String partner;
  final String unit;
  final double price;
  final IconData icon;

  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.partner,
    required this.unit,
    required this.price,
    required this.icon,
  });
}

class OrderLine {
  final Product product;
  final int quantity;

  const OrderLine({
    required this.product,
    required this.quantity,
  });

  double get subtotal => product.price * quantity;
}

enum OrderStatus {
  received,
  preparing,
  ready,
  delivering,
  delivered,
}

extension OrderStatusExtension on OrderStatus {
  String get label {
    switch (this) {
      case OrderStatus.received:
        return 'Pedido recebido';

      case OrderStatus.preparing:
        return 'Em preparação';

      case OrderStatus.ready:
        return 'Pronto para recolha';

      case OrderStatus.delivering:
        return 'Em entrega';

      case OrderStatus.delivered:
        return 'Entregue';
    }
  }

  IconData get icon {
    switch (this) {
      case OrderStatus.received:
        return Icons.receipt_long_outlined;

      case OrderStatus.preparing:
        return Icons.inventory_2_outlined;

      case OrderStatus.ready:
        return Icons.shopping_bag_outlined;

      case OrderStatus.delivering:
        return Icons.delivery_dining;

      case OrderStatus.delivered:
        return Icons.check_circle_outline;
    }
  }
}

class YafikaOrder {
  final String id;

  final String customerName;
  final String phone;
  final String address;

  final List<OrderLine> items;

  OrderStatus status;

  final DateTime createdAt;

  YafikaOrder({
    required this.id,
    required this.customerName,
    required this.phone,
    required this.address,
    required this.items,
    required this.status,
    required this.createdAt,
  });

  double get subtotal {
    return items.fold(
      0,
      (value, item) => value + item.subtotal,
    );
  }

  double get deliveryFee => 100;

  double get total => subtotal + deliveryFee;
}

// ============================================================
// STORE
// Depois esta classe será substituída por Repository + Supabase.
// ============================================================

class AppStore extends ChangeNotifier {
  final List<Product> products = const [
    Product(
      id: 1,
      name: 'Arroz Tastic',
      category: 'Supermercado',
      partner: 'Shoprite Beira',
      unit: '5 Kg',
      price: 335,
      icon: Icons.rice_bowl,
    ),
    Product(
      id: 2,
      name: 'Óleo de Cozinha',
      category: 'Supermercado',
      partner: 'Shoprite Beira',
      unit: '2 L',
      price: 264,
      icon: Icons.local_drink_outlined,
    ),
    Product(
      id: 3,
      name: 'Açúcar Branco',
      category: 'Supermercado',
      partner: 'Shoprite Beira',
      unit: '2 Kg',
      price: 180,
      icon: Icons.shopping_bag_outlined,
    ),
    Product(
      id: 4,
      name: 'Leite Longa Vida',
      category: 'Supermercado',
      partner: 'Shoprite Beira',
      unit: '1 L',
      price: 130,
      icon: Icons.local_drink,
    ),
    Product(
      id: 5,
      name: 'Pizza Familiar',
      category: 'Restaurante',
      partner: 'Yafika Food',
      unit: '1 unidade',
      price: 650,
      icon: Icons.local_pizza_outlined,
    ),
    Product(
      id: 6,
      name: 'Hambúrguer Especial',
      category: 'Restaurante',
      partner: 'Yafika Food',
      unit: '1 unidade',
      price: 420,
      icon: Icons.lunch_dining,
    ),
  ];

  final Map<int, int> _cart = {};

  final List<YafikaOrder> orders = [];

  AppStore() {
    orders.add(
      YafikaOrder(
        id: '#YF5486',
        customerName: 'Maria da Luz',
        phone: '84 000 0000',
        address: 'Chingussura, Beira',
        items: [
          OrderLine(
            product: products[0],
            quantity: 2,
          ),
          OrderLine(
            product: products[3],
            quantity: 1,
          ),
        ],
        status: OrderStatus.ready,
        createdAt: DateTime.now(),
      ),
    );
  }

  Map<int, int> get cart => Map.unmodifiable(_cart);

  int get cartCount {
    return _cart.values.fold(
      0,
      (value, quantity) => value + quantity,
    );
  }

  List<OrderLine> get cartLines {
    final lines = <OrderLine>[];

    for (final entry in _cart.entries) {
      final product = products.firstWhere(
        (product) => product.id == entry.key,
      );

      lines.add(
        OrderLine(
          product: product,
          quantity: entry.value,
        ),
      );
    }

    return lines;
  }

  double get cartSubtotal {
    return cartLines.fold(
      0,
      (value, item) => value + item.subtotal,
    );
  }

  double get cartTotal {
    if (_cart.isEmpty) {
      return 0;
    }

    return cartSubtotal + 100;
  }

  void addToCart(Product product) {
    _cart.update(
      product.id,
      (quantity) => quantity + 1,
      ifAbsent: () => 1,
    );

    notifyListeners();
  }

  void removeFromCart(Product product) {
    if (!_cart.containsKey(product.id)) {
      return;
    }

    final quantity = _cart[product.id]!;

    if (quantity <= 1) {
      _cart.remove(product.id);
    } else {
      _cart[product.id] = quantity - 1;
    }

    notifyListeners();
  }

  YafikaOrder createOrder({
    required String customerName,
    required String phone,
    required String address,
  }) {
    final order = YafikaOrder(
      id: '#YF${5487 + orders.length}',
      customerName: customerName,
      phone: phone,
      address: address,
      items: List<OrderLine>.from(cartLines),
      status: OrderStatus.received,
      createdAt: DateTime.now(),
    );

    orders.insert(0, order);

    _cart.clear();

    notifyListeners();

    return order;
  }

  void updateOrderStatus(
    YafikaOrder order,
    OrderStatus status,
  ) {
    order.status = status;

    notifyListeners();
  }

  int countByStatus(OrderStatus status) {
    return orders.where((order) => order.status == status).length;
  }
}

// ============================================================
// APP
// ============================================================

class YafikaApp extends StatefulWidget {
  const YafikaApp({super.key});

  @override
  State<YafikaApp> createState() => _YafikaAppState();
}

class _YafikaAppState extends State<YafikaApp> {
  final AppStore store = AppStore();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Yafika Delivery Market',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: YafikaColors.background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: YafikaColors.wine,
          primary: YafikaColors.wine,
          surface: YafikaColors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: YafikaColors.wine,
          foregroundColor: YafikaColors.white,
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: YafikaColors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: YafikaColors.border,
            ),
          ),
        ),
      ),
      home: CustomerShell(
        store: store,
      ),
    );
  }
}

// ============================================================
// CUSTOMER SHELL
// ============================================================

class CustomerShell extends StatefulWidget {
  final AppStore store;

  const CustomerShell({
    super.key,
    required this.store,
  });

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final pages = [
          HomeView(
            store: widget.store,
          ),
          OrdersView(
            store: widget.store,
          ),
          CartView(
            store: widget.store,
          ),
          ProfileView(
            store: widget.store,
          ),
        ];

        return Scaffold(
          body: SafeArea(
            child: pages[currentIndex],
          ),
          bottomNavigationBar: BottomNavigationBar(
            type: BottomNavigationBarType.fixed,
            selectedItemColor: YafikaColors.wine,
            unselectedItemColor: YafikaColors.textMuted,
            currentIndex: currentIndex,
            onTap: (index) {
              setState(() {
                currentIndex = index;
              });
            },
            items: [
              const BottomNavigationBarItem(
                icon: Icon(Icons.home_outlined),
                activeIcon: Icon(Icons.home),
                label: 'Início',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.receipt_long_outlined),
                label: 'Pedidos',
              ),
              BottomNavigationBarItem(
                icon: Badge(
                  label: Text(
                    '${widget.store.cartCount}',
                  ),
                  isLabelVisible: widget.store.cartCount > 0,
                  child: const Icon(
                    Icons.shopping_cart_outlined,
                  ),
                ),
                label: 'Carrinho',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.person_outline),
                label: 'Conta',
              ),
            ],
          ),
        );
      },
    );
  }
}

// ============================================================
// HOME
// ============================================================

class HomeView extends StatefulWidget {
  final AppStore store;

  const HomeView({
    super.key,
    required this.store,
  });

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  String search = '';

  @override
  Widget build(BuildContext context) {
    final products = widget.store.products.where((product) {
      final query = search.toLowerCase();

      return product.name.toLowerCase().contains(query) ||
          product.partner.toLowerCase().contains(query) ||
          product.category.toLowerCase().contains(query);
    }).toList();

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Container(
            color: YafikaColors.wine,
            padding: const EdgeInsets.fromLTRB(
              20,
              18,
              20,
              28,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.delivery_dining,
                      size: 42,
                      color: YafikaColors.white,
                    ),
                    SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'YAFIKA',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 27,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                          ),
                        ),
                        Text(
                          'DELIVERY MARKET',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            letterSpacing: 2,
                          ),
                        ),
                      ],
                    ),
                    Spacer(),
                    Icon(
                      Icons.notifications_none,
                      color: Colors.white,
                    ),
                  ],
                ),

                const SizedBox(height: 28),

                const Text(
                  'Olá, Elto 👋',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),

                const SizedBox(height: 4),

                const Text(
                  'Entregamos tudo\naté você!',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),

                const SizedBox(height: 22),

                TextField(
                  onChanged: (value) {
                    setState(() {
                      search = value;
                    });
                  },
                  decoration: const InputDecoration(
                    hintText: 'Buscar produtos, lojas...',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ],
            ),
          ),
        ),

        SliverPadding(
          padding: const EdgeInsets.all(18),
          sliver: SliverList(
            delegate: SliverChildListDelegate(
              [
                const Text(
                  'O que procura?',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 16),

                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CategoryButton(
                      icon: Icons.storefront_outlined,
                      label: 'Supermercados',
                    ),
                    CategoryButton(
                      icon: Icons.restaurant_outlined,
                      label: 'Restaurantes',
                    ),
                    CategoryButton(
                      icon: Icons.local_pharmacy_outlined,
                      label: 'Farmácias',
                    ),
                    CategoryButton(
                      icon: Icons.shopping_bag_outlined,
                      label: 'Lojas',
                    ),
                  ],
                ),

                const SizedBox(height: 15),

                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    CategoryButton(
                      icon: Icons.flight_outlined,
                      label: 'Aeroporto',
                    ),
                    CategoryButton(
                      icon: Icons.local_shipping_outlined,
                      label: 'Entregas',
                    ),
                    CategoryButton(
                      icon: Icons.business_outlined,
                      label: 'Empresas',
                    ),
                    CategoryButton(
                      icon: Icons.more_horiz,
                      label: 'Mais',
                    ),
                  ],
                ),

                const SizedBox(height: 25),

                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: YafikaColors.wine,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Text(
                              'OFERTAS ESPECIAIS',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Descontos até 30%',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Nas lojas selecionadas',
                              style: TextStyle(
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.shopping_basket_outlined,
                        color: Colors.white,
                        size: 55,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Produtos populares',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Ver todos',
                      style: TextStyle(
                        color: YafikaColors.wine,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                ...products.map(
                  (product) => ProductCard(
                    product: product,
                    onAdd: () {
                      widget.store.addToCart(product);

                      ScaffoldMessenger.of(context)
                          .hideCurrentSnackBar();

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            '${product.name} adicionado ao carrinho.',
                          ),
                          duration: const Duration(
                            milliseconds: 900,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// CATEGORY
// ============================================================

class CategoryButton extends StatelessWidget {
  final IconData icon;
  final String label;

  const CategoryButton({
    super.key,
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      child: Column(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: YafikaColors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: YafikaColors.border,
              ),
            ),
            child: Icon(
              icon,
              color: YafikaColors.wine,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// PRODUCT CARD
// ============================================================

class ProductCard extends StatelessWidget {
  final Product product;
  final VoidCallback onAdd;

  const ProductCard({
    super.key,
    required this.product,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(
        bottom: 12,
      ),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: YafikaColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: YafikaColors.border,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              color: YafikaColors.wineSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              product.icon,
              color: YafikaColors.wine,
              size: 34,
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.partner,
                  style: const TextStyle(
                    color: YafikaColors.textMuted,
                    fontSize: 11,
                  ),
                ),
                Text(
                  product.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                Text(
                  product.unit,
                  style: const TextStyle(
                    color: YafikaColors.textMuted,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${product.price.toStringAsFixed(0)} MT',
                  style: const TextStyle(
                    color: YafikaColors.wine,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),

          IconButton.filled(
            onPressed: onAdd,
            style: IconButton.styleFrom(
              backgroundColor: YafikaColors.wine,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(
              Icons.add,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// CART
// ============================================================

class CartView extends StatelessWidget {
  final AppStore store;

  const CartView({
    super.key,
    required this.store,
  });

  @override
  Widget build(BuildContext context) {
    if (store.cartLines.isEmpty) {
      return const EmptyView(
        icon: Icons.shopping_cart_outlined,
        title: 'O seu carrinho está vazio',
        subtitle: 'Adicione alguns produtos para continuar.',
      );
    }

    return Scaffold(
      backgroundColor: YafikaColors.background,
      appBar: AppBar(
        title: const Text('Meu carrinho'),
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          ...store.cartLines.map(
            (line) => Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(
                    line.product.icon,
                    color: YafikaColors.wine,
                    size: 36,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          line.product.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${line.product.price.toStringAsFixed(0)} MT',
                          style: const TextStyle(
                            color: YafikaColors.wine,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      store.removeFromCart(
                        line.product,
                      );
                    },
                    icon: const Icon(
                      Icons.remove_circle_outline,
                    ),
                  ),
                  Text(
                    '${line.quantity}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      store.addToCart(
                        line.product,
                      );
                    },
                    icon: const Icon(
                      Icons.add_circle,
                      color: YafikaColors.wine,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 10),

          PriceLine(
            label: 'Subtotal',
            value: store.cartSubtotal,
          ),

          const PriceLine(
            label: 'Taxa de entrega',
            value: 100,
          ),

          const Divider(height: 30),

          PriceLine(
            label: 'Total',
            value: store.cartTotal,
            strong: true,
          ),

          const SizedBox(height: 25),

          SizedBox(
            height: 54,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: YafikaColors.wine,
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CheckoutPage(
                      store: store,
                    ),
                  ),
                );
              },
              child: const Text(
                'CONTINUAR',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PriceLine extends StatelessWidget {
  final String label;
  final double value;
  final bool strong;

  const PriceLine({
    super.key,
    required this.label,
    required this.value,
    this.strong = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 5,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: strong ? 18 : 14,
              fontWeight:
                  strong ? FontWeight.w800 : FontWeight.normal,
            ),
          ),
          Text(
            '${value.toStringAsFixed(0)} MT',
            style: TextStyle(
              fontSize: strong ? 19 : 14,
              color: strong
                  ? YafikaColors.wine
                  : YafikaColors.text,
              fontWeight:
                  strong ? FontWeight.w900 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// CHECKOUT
// ============================================================

class CheckoutPage extends StatefulWidget {
  final AppStore store;

  const CheckoutPage({
    super.key,
    required this.store,
  });

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final nameController = TextEditingController(
    text: 'Elton Mucavele',
  );

  final phoneController = TextEditingController(
    text: '84 123 4567',
  );

  final addressController = TextEditingController(
    text: 'Ponta-Gêa, Beira',
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Finalizar pedido',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Dados da entrega',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 18),

          TextField(
            controller: nameController,
            decoration: const InputDecoration(
              labelText: 'Nome',
              prefixIcon: Icon(
                Icons.person_outline,
              ),
            ),
          ),

          const SizedBox(height: 12),

          TextField(
            controller: phoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Telefone',
              prefixIcon: Icon(
                Icons.phone_outlined,
              ),
            ),
          ),

          const SizedBox(height: 12),

          TextField(
            controller: addressController,
            decoration: const InputDecoration(
              labelText: 'Endereço de entrega',
              prefixIcon: Icon(
                Icons.location_on_outlined,
              ),
            ),
          ),

          const SizedBox(height: 28),

          const Text(
            'Método de pagamento',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: YafikaColors.wine,
              ),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.payments_outlined,
                  color: YafikaColors.wine,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Pagamento na entrega',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  Icons.check_circle,
                  color: YafikaColors.wine,
                ),
              ],
            ),
          ),

          const SizedBox(height: 30),

          PriceLine(
            label: 'Total do pedido',
            value: widget.store.cartTotal,
            strong: true,
          ),

          const SizedBox(height: 20),

          SizedBox(
            height: 54,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: YafikaColors.wine,
              ),
              onPressed: () {
                if (nameController.text.trim().isEmpty ||
                    phoneController.text.trim().isEmpty ||
                    addressController.text.trim().isEmpty) {
                  return;
                }

                final order = widget.store.createOrder(
                  customerName:
                      nameController.text.trim(),
                  phone: phoneController.text.trim(),
                  address: addressController.text.trim(),
                );

                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OrderSuccessPage(
                      order: order,
                    ),
                  ),
                );
              },
              child: const Text(
                'CONFIRMAR PEDIDO',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// SUCCESS
// ============================================================

class OrderSuccessPage extends StatelessWidget {
  final YafikaOrder order;

  const OrderSuccessPage({
    super.key,
    required this.order,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: const BoxDecoration(
                  color: YafikaColors.wine,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check,
                  color: Colors.white,
                  size: 62,
                ),
              ),

              const SizedBox(height: 28),

              const Text(
                'Pedido realizado!',
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                ),
              ),

              const SizedBox(height: 10),

              Text(
                '${order.id}\nRecebemos o seu pedido.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: YafikaColors.textMuted,
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 35),

              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        YafikaColors.wine,
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  child: const Text(
                    'CONTINUAR',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// CUSTOMER ORDERS
// ============================================================

class OrdersView extends StatelessWidget {
  final AppStore store;

  const OrdersView({
    super.key,
    required this.store,
  });

  @override
  Widget build(BuildContext context) {
    if (store.orders.isEmpty) {
      return const EmptyView(
        icon: Icons.receipt_long_outlined,
        title: 'Sem pedidos',
        subtitle: 'Os seus pedidos aparecerão aqui.',
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Meus pedidos'),
        automaticallyImplyLeading: false,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(18),
        itemCount: store.orders.length,
        itemBuilder: (_, index) {
          final order = store.orders[index];

          return OrderCard(
            order: order,
          );
        },
      ),
    );
  }
}

class OrderCard extends StatelessWidget {
  final YafikaOrder order;

  const OrderCard({
    super.key,
    required this.order,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: YafikaColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                order.id,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Spacer(),
              Text(
                '${order.total.toStringAsFixed(0)} MT',
                style: const TextStyle(
                  color: YafikaColors.wine,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              Icon(
                order.status.icon,
                color: YafikaColors.wine,
              ),
              const SizedBox(width: 8),
              Text(
                order.status.label,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),

          const SizedBox(height: 15),

          OrderProgress(
            status: order.status,
          ),
        ],
      ),
    );
  }
}

class OrderProgress extends StatelessWidget {
  final OrderStatus status;

  const OrderProgress({
    super.key,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(
        OrderStatus.values.length,
        (index) {
          final active = index <= status.index;

          return Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(
                horizontal: 2,
              ),
              height: 5,
              decoration: BoxDecoration(
                color: active
                    ? YafikaColors.wine
                    : YafikaColors.border,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ============================================================
// PROFILE + DEMO ROLES
// ============================================================

class ProfileView extends StatelessWidget {
  final AppStore store;

  const ProfileView({
    super.key,
    required this.store,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Conta'),
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const CircleAvatar(
            radius: 40,
            backgroundColor: YafikaColors.wine,
            child: Icon(
              Icons.person,
              color: Colors.white,
              size: 44,
            ),
          ),

          const SizedBox(height: 12),

          const Center(
            child: Text(
              'Elton Mucavele',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),

          const SizedBox(height: 35),

          const Text(
            'MODO DEMONSTRAÇÃO',
            style: TextStyle(
              color: YafikaColors.textMuted,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),

          const SizedBox(height: 12),

          DemoRoleButton(
            icon: Icons.storefront,
            title: 'App Parceiro',
            subtitle: 'Receber e preparar pedidos',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PartnerPage(
                    store: store,
                  ),
                ),
              );
            },
          ),

          DemoRoleButton(
            icon: Icons.delivery_dining,
            title: 'App Motorista',
            subtitle: 'Recolher e entregar pedidos',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DriverPage(
                    store: store,
                  ),
                ),
              );
            },
          ),

          DemoRoleButton(
            icon: Icons.dashboard_outlined,
            title: 'Painel Administrador',
            subtitle: 'Monitorizar toda a plataforma',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AdminPage(
                    store: store,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class DemoRoleButton extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const DemoRoleButton({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        tileColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        leading: CircleAvatar(
          backgroundColor: YafikaColors.wineSoft,
          child: Icon(
            icon,
            color: YafikaColors.wine,
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
          ),
        ),
        subtitle: Text(subtitle),
        trailing: const Icon(
          Icons.chevron_right,
        ),
        onTap: onTap,
      ),
    );
  }
}

// ============================================================
// PARTNER
// ============================================================

class PartnerPage extends StatelessWidget {
  final AppStore store;

  const PartnerPage({
    super.key,
    required this.store,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (_, __) {
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Parceiro • Shoprite Beira',
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const Text(
                'Pedidos',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),

              const SizedBox(height: 18),

              ...store.orders
                  .where(
                    (order) =>
                        order.status !=
                            OrderStatus.delivered &&
                        order.status !=
                            OrderStatus.delivering,
                  )
                  .map(
                    (order) => OperationalOrderCard(
                      order: order,
                      buttonLabel:
                          partnerButtonLabel(order.status),
                      onPressed:
                          partnerAction(store, order),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }

  static String partnerButtonLabel(
    OrderStatus status,
  ) {
    switch (status) {
      case OrderStatus.received:
        return 'ACEITAR PEDIDO';

      case OrderStatus.preparing:
        return 'MARCAR COMO PRONTO';

      case OrderStatus.ready:
        return 'AGUARDANDO MOTORISTA';

      default:
        return 'PROCESSADO';
    }
  }

  static VoidCallback? partnerAction(
    AppStore store,
    YafikaOrder order,
  ) {
    if (order.status == OrderStatus.received) {
      return () {
        store.updateOrderStatus(
          order,
          OrderStatus.preparing,
        );
      };
    }

    if (order.status == OrderStatus.preparing) {
      return () {
        store.updateOrderStatus(
          order,
          OrderStatus.ready,
        );
      };
    }

    return null;
  }
}

// ============================================================
// DRIVER
// ============================================================

class DriverPage extends StatelessWidget {
  final AppStore store;

  const DriverPage({
    super.key,
    required this.store,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (_, __) {
        final deliveries = store.orders.where(
          (order) =>
              order.status == OrderStatus.ready ||
              order.status == OrderStatus.delivering,
        );

        return Scaffold(
          appBar: AppBar(
            title: const Text('Motorista'),
            actions: const [
              Padding(
                padding: EdgeInsets.only(right: 18),
                child: Center(
                  child: Text(
                    '● Online',
                    style: TextStyle(
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const Text(
                'Entregas',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),

              const SizedBox(height: 18),

              if (deliveries.isEmpty)
                const EmptyView(
                  icon: Icons.delivery_dining,
                  title: 'Sem entregas',
                  subtitle:
                      'Novas solicitações aparecerão aqui.',
                ),

              ...deliveries.map(
                (order) => OperationalOrderCard(
                  order: order,
                  buttonLabel:
                      order.status == OrderStatus.ready
                          ? 'ACEITAR ENTREGA'
                          : 'CONFIRMAR ENTREGA',
                  onPressed: () {
                    store.updateOrderStatus(
                      order,
                      order.status == OrderStatus.ready
                          ? OrderStatus.delivering
                          : OrderStatus.delivered,
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ============================================================
// ADMIN
// ============================================================

class AdminPage extends StatelessWidget {
  final AppStore store;

  const AdminPage({
    super.key,
    required this.store,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (_, __) {
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Yafika Admin',
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const Text(
                'Dashboard',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                ),
              ),

              const SizedBox(height: 18),

              GridView.count(
                shrinkWrap: true,
                physics:
                    const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                childAspectRatio: 1.55,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                children: [
                  MetricCard(
                    title: 'Pedidos',
                    value: '${store.orders.length}',
                    icon: Icons.receipt_long_outlined,
                  ),
                  const MetricCard(
                    title: 'Motoristas online',
                    value: '12',
                    icon: Icons.delivery_dining,
                  ),
                  const MetricCard(
                    title: 'Parceiros activos',
                    value: '8',
                    icon: Icons.storefront_outlined,
                  ),
                  MetricCard(
                    title: 'Entregues',
                    value:
                        '${store.countByStatus(OrderStatus.delivered)}',
                    icon: Icons.check_circle_outline,
                  ),
                ],
              ),

              const SizedBox(height: 28),

              const Text(
                'Pedidos recentes',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),

              const SizedBox(height: 12),

              ...store.orders.map(
                (order) => Container(
                  margin:
                      const EdgeInsets.only(bottom: 10),
                  padding:
                      const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius:
                        BorderRadius.circular(15),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Text(
                              order.id,
                              style: const TextStyle(
                                fontWeight:
                                    FontWeight.w900,
                              ),
                            ),
                            Text(
                              order.customerName,
                            ),
                            Text(
                              '${order.total.toStringAsFixed(0)} MT',
                              style: const TextStyle(
                                color:
                                    YafikaColors.wine,
                                fontWeight:
                                    FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      DropdownButton<OrderStatus>(
                        value: order.status,
                        underline:
                            const SizedBox.shrink(),
                        items: OrderStatus.values
                            .map(
                              (status) =>
                                  DropdownMenuItem(
                                value: status,
                                child: Text(
                                  status.label,
                                  style:
                                      const TextStyle(
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (status) {
                          if (status == null) {
                            return;
                          }

                          store.updateOrderStatus(
                            order,
                            status,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;

  const MetricCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: YafikaColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment:
            MainAxisAlignment.spaceBetween,
        children: [
          Icon(
            icon,
            color: YafikaColors.wine,
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            title,
            style: const TextStyle(
              color: YafikaColors.textMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// OPERATIONAL CARD
// ============================================================

class OperationalOrderCard extends StatelessWidget {
  final YafikaOrder order;
  final String buttonLabel;
  final VoidCallback? onPressed;

  const OperationalOrderCard({
    super.key,
    required this.order,
    required this.buttonLabel,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(
        bottom: 14,
      ),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: YafikaColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                order.id,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Spacer(),
              Text(
                order.status.label,
                style: const TextStyle(
                  color: YafikaColors.wine,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Text(
            order.customerName,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
            ),
          ),

          Text(
            order.address,
            style: const TextStyle(
              color: YafikaColors.textMuted,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            '${order.items.length} itens • ${order.total.toStringAsFixed(0)} MT',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 15),

          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor:
                    YafikaColors.wine,
              ),
              onPressed: onPressed,
              child: Text(
                buttonLabel,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// EMPTY
// ============================================================

class EmptyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const EmptyView({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(35),
        child: Column(
          mainAxisAlignment:
              MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 70,
              color: YafikaColors.wine,
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: YafikaColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}