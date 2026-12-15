import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/notification_models.dart';
import '../data/notification_repository.dart';

final notificationsProvider = FutureProvider.autoDispose<NotificationPage>(
  (ref) => ref.watch(notificationRepositoryProvider).list(),
);

/// For the badge on the account screen. Errors count as zero: a badge must
/// never break a screen. Push will refresh it once Firebase is connected.
final unreadNotificationsProvider = FutureProvider.autoDispose<int>((ref) async {
  try {
    return (await ref.watch(notificationRepositoryProvider).list()).unreadCount;
  } catch (_) {
    return 0;
  }
});
