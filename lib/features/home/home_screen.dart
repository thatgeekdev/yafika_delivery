import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_flavor.dart';
import '../../core/config/config_providers.dart';
import '../../core/router/app_router.dart';
import '../../core/session/session_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/brand_widgets.dart';
import '../../core/widgets/sign_in_prompt.dart';
import '../../core/widgets/theme_mode_widgets.dart';
import '../courier/presentation/courier_providers.dart';
import '../notifications/presentation/notification_providers.dart';
import '../order/presentation/order_providers.dart';
import 'account_dashboard.dart';

/// Separador "Conta" das duas apps: quem sou, atalhos, aspecto e sair.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const String slogan = 'Fast. Reliable. Delivered.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flavor = ref.watch(appFlavorProvider);
    final session = ref.watch(sessionControllerProvider);

    return Scaffold(
      body: session is SignedIn
          ? _SignedInView(user: session.user.name, first: session.user.firstName, phone: session.user.phone, flavor: flavor)
          : const _GuestView(),
    );
  }
}

/// Visitante (só na app do cliente): convite a entrar e o aspecto da app.
class _GuestView extends StatelessWidget {
  const _GuestView();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 24),
          GestureDetector(
            key: const Key('home-logo'),
            onLongPress: () => context.push(AppRoutes.diagnostics),
            child: const Center(child: BrandMark(size: 72)),
          ),
          const SizedBox(height: 8),
          const SignInPrompt(
            message: 'Entre para pedir, ver os seus pedidos e guardar as suas moradas.',
            icon: Icons.person_outline_rounded,
          ),
          const SizedBox(height: 8),
          const ThemeModeSelector(),
        ],
      ),
    );
  }
}

class _SignedInView extends ConsumerWidget {
  const _SignedInView({
    required this.user,
    required this.first,
    required this.phone,
    required this.flavor,
  });

  final String user;
  final String first;
  final String phone;
  final AppFlavor flavor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;
    final isCustomer = flavor == AppFlavor.cliente;

    final list = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: [
        BrandHeader(
          bottomPadding: 28,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // Long-press opens the hidden diagnostics screen (support).
                  GestureDetector(
                    key: const Key('home-logo'),
                    onLongPress: () => context.push(AppRoutes.diagnostics),
                    child: const BrandMark(size: 40, onDark: true),
                  ),
                  const Spacer(),
                  IconButton(
                    key: const Key('home-logout'),
                    tooltip: 'Sair',
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.18),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.logout_rounded),
                    onPressed: () =>
                        ref.read(sessionControllerProvider.notifier).logout(),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.gold,
                    child: Text(
                      _initials(user),
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: AppColors.wineDark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Olá, $first!',
                          key: const Key('home-greeting'),
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (phone.isNotEmpty)
                          Text(
                            phone,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            flavor.audienceLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isCustomer) const CustomerDashboard() else const CourierDashboard(),
              const SizedBox(height: 20),
              if (isCustomer) ...[
                _AccountTile(
                  tileKey: const Key('home-addresses'),
                  icon: Icons.place_outlined,
                  title: 'As minhas moradas',
                  subtitle: 'Onde entregamos os seus pedidos',
                  onTap: () => context.push(AppRoutes.addresses),
                ),
                _AccountTile(
                  tileKey: const Key('home-orders'),
                  icon: Icons.receipt_long_outlined,
                  title: 'Os meus pedidos',
                  subtitle: 'Estado, pagamentos e comprovativos',
                  onTap: () => context.go(AppRoutes.orders),
                ),
              ],
              _AccountTile(
                tileKey: const Key('home-notifications'),
                icon: Icons.notifications_none_rounded,
                title: 'Notificações',
                subtitle: 'Avisos sobre ${isCustomer ? 'os seus pedidos' : 'as suas entregas'}',
                badge: unread,
                onTap: () => context.push(AppRoutes.notifications),
              ),
              const SizedBox(height: 8),
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: ThemeModeSelector(),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: Text(
                  HomeScreen.slogan,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(unreadNotificationsProvider);
        try {
          if (isCustomer) {
            await ref.refresh(ordersProvider.future);
          } else {
            await ref.refresh(courierEarningsProvider.future);
          }
        } catch (_) {
          // The dashboard shows its own retry button.
        }
      },
      child: list,
    );
  }

  /// "Maria Joaquina" -> "MJ"; one name -> its first letter.
  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();

    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({
    required this.tileKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge = 0,
  });

  final Key tileKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          key: tileKey,
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Badge(
              isLabelVisible: badge > 0,
              label: Text('$badge'),
              child: Icon(icon, color: scheme.primary),
            ),
          ),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right_rounded),
        ),
      ),
    );
  }
}
