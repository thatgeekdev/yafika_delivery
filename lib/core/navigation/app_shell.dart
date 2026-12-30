import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/cart/presentation/cart_controller.dart';
import '../../features/courier/presentation/courier_providers.dart';
import '../config/app_flavor.dart';
import '../config/config_providers.dart';
import '../theme/app_colors.dart';

/// Um separador da barra de baixo.
class ShellTab {
  const ShellTab({
    required this.key,
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String key;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Separadores da app do cliente. A ordem é a mesma dos ramos do router.
const List<ShellTab> customerTabs = [
  ShellTab(
    key: 'tab-home',
    label: 'Início',
    icon: Icons.storefront_outlined,
    selectedIcon: Icons.storefront_rounded,
  ),
  ShellTab(
    key: 'tab-orders',
    label: 'Pedidos',
    icon: Icons.receipt_long_outlined,
    selectedIcon: Icons.receipt_long_rounded,
  ),
  ShellTab(
    key: 'tab-cart',
    label: 'Carrinho',
    icon: Icons.shopping_bag_outlined,
    selectedIcon: Icons.shopping_bag_rounded,
  ),
  ShellTab(
    key: 'tab-account',
    label: 'Conta',
    icon: Icons.person_outline_rounded,
    selectedIcon: Icons.person_rounded,
  ),
];

/// Separadores da app do entregador.
const List<ShellTab> courierTabs = [
  ShellTab(
    key: 'tab-home',
    label: 'Início',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
  ),
  ShellTab(
    key: 'tab-delivery',
    label: 'Entrega',
    icon: Icons.delivery_dining_outlined,
    selectedIcon: Icons.delivery_dining_rounded,
  ),
  ShellTab(
    key: 'tab-earnings',
    label: 'Ganhos',
    icon: Icons.payments_outlined,
    selectedIcon: Icons.payments_rounded,
  ),
  ShellTab(
    key: 'tab-account',
    label: 'Conta',
    icon: Icons.person_outline_rounded,
    selectedIcon: Icons.person_rounded,
  ),
];

/// Moldura das duas apps: o ecrã do separador activo e a barra de baixo.
///
/// Na app do entregador a barra só aparece depois de a candidatura ser
/// aprovada; antes disso o entregador vê apenas o formulário ou o estado.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flavor = ref.watch(appFlavorProvider);
    final isCustomer = flavor == AppFlavor.cliente;
    final tabs = isCustomer ? customerTabs : courierTabs;
    final showBar = isCustomer || ref.watch(courierApprovedProvider);
    final cartCount = isCustomer ? ref.watch(cartProvider.select((s) => s.cart.itemCount)) : 0;

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: showBar
          ? _YafikaNavigationBar(
              tabs: tabs,
              selectedIndex: navigationShell.currentIndex,
              badges: {if (cartCount > 0) 'tab-cart': cartCount},
              onSelected: (index) => navigationShell.goBranch(
                index,
                // Tocar no separador em que já está volta ao início dele.
                initialLocation: index == navigationShell.currentIndex,
              ),
            )
          : null,
    );
  }
}

class _YafikaNavigationBar extends StatelessWidget {
  const _YafikaNavigationBar({
    required this.tabs,
    required this.selectedIndex,
    required this.badges,
    required this.onSelected,
  });

  final List<ShellTab> tabs;
  final int selectedIndex;
  final Map<String, int> badges;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: AppColors.wine.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: NavigationBar(
          key: const Key('bottom-bar'),
          selectedIndex: selectedIndex,
          onDestinationSelected: onSelected,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: [
            for (final tab in tabs)
              NavigationDestination(
                key: Key(tab.key),
                label: tab.label,
                icon: _icon(tab, tab.icon, badges[tab.key]),
                selectedIcon: _icon(tab, tab.selectedIcon, badges[tab.key]),
              ),
          ],
        ),
      ),
    );
  }

  Widget _icon(ShellTab tab, IconData data, int? badge) {
    final icon = Icon(data);
    if (badge == null) return icon;

    return Badge(
      key: Key('${tab.key}-badge'),
      label: Text('$badge'),
      child: icon,
    );
  }
}
