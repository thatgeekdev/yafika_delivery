import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/network_providers.dart';
import 'notification_models.dart';

class NotificationRepository {
  NotificationRepository(this._api);

  final ApiClient _api;

  Future<NotificationPage> list() async {
    final response = await _api.get('/me/notifications', query: {'per_page': 50});
    final data = response.data;

    return NotificationPage(
      items: [
        if (data is List)
          for (final n in data)
            if (n is Map) AppNotification.fromJson(n.map((k, v) => MapEntry(k.toString(), v))),
      ],
      unreadCount: (response.meta['unread_count'] as num?)?.toInt() ?? 0,
    );
  }

  Future<void> markRead(String id) async {
    await _api.post('/me/notifications/$id/read');
  }

  Future<void> markAllRead() async {
    await _api.post('/me/notifications/read-all');
  }
}

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => NotificationRepository(ref.watch(apiClientProvider)),
);
