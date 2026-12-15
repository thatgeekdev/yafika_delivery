import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/address/presentation/address_form_screen.dart';
import '../../features/address/presentation/addresses_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/reset_password_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/cart/presentation/cart_screen.dart';
import '../../features/checkout/presentation/checkout_screen.dart';
import '../../features/courier/presentation/active_delivery_screen.dart';
import '../../features/courier/presentation/courier_gate.dart';
import '../../features/courier/presentation/earnings_screen.dart';
import '../../features/catalog/presentation/store_list_screen.dart';
import '../../features/catalog/presentation/store_screen.dart';
import '../../features/diagnostics/presentation/diagnostics_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/order/presentation/order_detail_screen.dart';
import '../../features/order/presentation/orders_screen.dart';
import '../config/app_flavor.dart';
import '../config/config_providers.dart';
import '../session/session_controller.dart';

/// Route paths, kept in one place so screens never hard-code strings.
abstract final class AppRoutes {
  static const String splash = '/arranque';
  static const String home = '/';
  static const String account = '/conta';
  static const String cart = '/carrinho';
  static const String checkout = '/finalizar';
  static const String orders = '/pedidos';
  static const String notifications = '/notificacoes';
  static const String addresses = '/moradas';
  static const String addressNew = '/moradas/nova';
  static const String storePrefix = '/lojas';
  static const String login = '/entrar';
  static const String register = '/registar';
  static const String resetPassword = '/recuperar';
  static const String activeDelivery = '/entrega';
  static const String earnings = '/ganhos';
  static const String diagnostics = '/diagnostico';

  /// Reachable without a session.
  static const Set<String> public = {login, register, resetPassword};
}

/// Decides where the user must be, given the session. Pure, so it is easy to test.
/// Returns null to stay on [location].
///
/// With [guestBrowsing] (customer app) the home and the stores can be seen
/// without an account; signing in is asked only when it is needed.
String? sessionRedirect(
  SessionState session,
  String location, {
  bool guestBrowsing = false,
}) {
  // Support screen: always reachable.
  if (location == AppRoutes.diagnostics) return null;

  return switch (session) {
    SessionLoading() => location == AppRoutes.splash ? null : AppRoutes.splash,
    SignedOut() =>
      AppRoutes.public.contains(location) ||
              (guestBrowsing &&
                  (location == AppRoutes.home ||
                      location == AppRoutes.cart ||
                      location.startsWith('${AppRoutes.storePrefix}/')))
          ? null
          : AppRoutes.login,
    SignedIn() =>
      (AppRoutes.public.contains(location) || location == AppRoutes.splash)
          ? AppRoutes.home
          : null,
  };
}

final appRouterProvider = Provider<GoRouter>((ref) {
  // Tells go_router to re-run `redirect` whenever the session changes.
  final refresh = ValueNotifier<int>(0);
  ref.listen<SessionState>(sessionControllerProvider, (_, _) => refresh.value++);

  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refresh,
    redirect: (context, state) => sessionRedirect(
      ref.read(sessionControllerProvider),
      state.uri.path,
      guestBrowsing: ref.read(appFlavorProvider) == AppFlavor.cliente,
    ),
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.home,
        // Customers start on the stores; couriers on their own home.
        builder: (context, state) => ref.read(appFlavorProvider) == AppFlavor.cliente
            ? const StoreListScreen()
            : const CourierGate(),
      ),
      GoRoute(
        path: AppRoutes.activeDelivery,
        builder: (context, state) => const ActiveDeliveryScreen(),
      ),
      GoRoute(
        path: AppRoutes.earnings,
        builder: (context, state) => const EarningsScreen(),
      ),
      GoRoute(
        path: AppRoutes.cart,
        builder: (context, state) => const CartScreen(),
      ),
      GoRoute(
        path: AppRoutes.checkout,
        builder: (context, state) => const CheckoutScreen(),
      ),
      GoRoute(
        path: AppRoutes.orders,
        builder: (context, state) => const OrdersScreen(),
      ),
      GoRoute(
        path: AppRoutes.notifications,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '${AppRoutes.orders}/:id',
        builder: (context, state) => OrderDetailScreen(
          orderId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
        ),
      ),
      GoRoute(
        path: AppRoutes.addresses,
        builder: (context, state) =>
            AddressesScreen(pick: state.uri.queryParameters['pick'] == '1'),
      ),
      GoRoute(
        path: AppRoutes.addressNew,
        builder: (context, state) => const AddressFormScreen(),
      ),
      GoRoute(
        path: AppRoutes.account,
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '${AppRoutes.storePrefix}/:id',
        builder: (context, state) =>
            StoreScreen(storeId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.resetPassword,
        builder: (context, state) => const ResetPasswordScreen(),
      ),
      GoRoute(
        path: AppRoutes.diagnostics,
        builder: (context, state) => const DiagnosticsScreen(),
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
