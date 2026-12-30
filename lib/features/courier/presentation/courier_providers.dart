import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/session/session_controller.dart';
import '../data/application_repository.dart';
import '../data/courier_models.dart';
import '../data/courier_repository.dart';

/// How often the home screen asks the server for new offers and progress.
/// Push notifications replace this later; polling stays as the fallback.
const Duration courierRefreshInterval = Duration(seconds: 10);

/// How often the position is sent while the courier is online.
const Duration courierLocationInterval = Duration(seconds: 30);

final courierStatusProvider = FutureProvider.autoDispose<CourierStatus>(
  (ref) => ref.watch(courierRepositoryProvider).status(),
);

final courierOffersProvider = FutureProvider.autoDispose<List<CourierOffer>>(
  (ref) => ref.watch(courierRepositoryProvider).offers(),
);

final activeDeliveryProvider = FutureProvider.autoDispose<ActiveDelivery?>(
  (ref) => ref.watch(courierRepositoryProvider).activeDelivery(),
);

final courierEarningsProvider = FutureProvider.autoDispose<Earnings>(
  (ref) => ref.watch(courierRepositoryProvider).earnings(),
);

final courierCashProvider = FutureProvider.autoDispose<CashInfo>(
  (ref) => ref.watch(courierRepositoryProvider).cash(),
);

/// Opens a place in the phone's maps/navigation app.
abstract interface class MapLauncher {
  Future<bool> open(double latitude, double longitude, {String? label});
}

class UrlMapLauncher implements MapLauncher {
  @override
  Future<bool> open(double latitude, double longitude, {String? label}) {
    // The `geo:` scheme opens whichever maps app the courier prefers.
    final uri = Uri.parse('geo:$latitude,$longitude?q=$latitude,$longitude');
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

final mapLauncherProvider = Provider<MapLauncher>((ref) => UrlMapLauncher());

/// Calls a phone number (the customer's, while the delivery is active).
abstract interface class PhoneLauncher {
  Future<bool> call(String phone);
}

class UrlPhoneLauncher implements PhoneLauncher {
  @override
  Future<bool> call(String phone) =>
      launchUrl(Uri(scheme: 'tel', path: phone));
}

final phoneLauncherProvider = Provider<PhoneLauncher>((ref) => UrlPhoneLauncher());

/// Whether the courier is approved: only then the app shows the bottom bar.
///
/// The role is given when the application is approved, so it settles the
/// question without a request; otherwise the application itself is asked.
final courierApprovedProvider = Provider<bool>((ref) {
  final session = ref.watch(sessionControllerProvider);
  if (session is SignedIn && session.user.hasRole('entregador')) return true;

  return ref.watch(courierApplicationProvider).valueOrNull?.isApproved ?? false;
});
