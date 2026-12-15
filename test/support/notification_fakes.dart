import 'package:yafika_delivery/features/notifications/data/notification_models.dart';
import 'package:yafika_delivery/features/notifications/data/notification_repository.dart';

AppNotification testNotification({
  String id = 'N1',
  String type = 'order_accepted',
  bool read = false,
  int? orderId = 9,
}) => AppNotification(
  id: id,
  type: type,
  title: 'Pedido aceite',
  body: 'A loja aceitou o pedido YF-000009 e já está a tratar dele.',
  createdAt: DateTime.utc(2026, 12, 15, 12),
  readAt: read ? DateTime.utc(2026, 12, 15, 13) : null,
  orderId: orderId,
);

class FakeNotificationRepository implements NotificationRepository {
  FakeNotificationRepository([List<AppNotification>? items]) : items = items ?? [];

  List<AppNotification> items;
  final List<String> markedRead = [];
  int markAllCalls = 0;

  int get unread => items.where((n) => !n.isRead).length;

  @override
  Future<NotificationPage> list() async => NotificationPage(items: List.of(items), unreadCount: unread);

  @override
  Future<void> markRead(String id) async {
    markedRead.add(id);
    items = [
      for (final n in items)
        if (n.id == id && !n.isRead)
          AppNotification(
            id: n.id,
            type: n.type,
            title: n.title,
            body: n.body,
            createdAt: n.createdAt,
            readAt: DateTime.utc(2026, 12, 15, 14),
            orderId: n.orderId,
          )
        else
          n,
    ];
  }

  @override
  Future<void> markAllRead() async {
    markAllCalls++;
    items = [
      for (final n in items)
        AppNotification(
          id: n.id,
          type: n.type,
          title: n.title,
          body: n.body,
          createdAt: n.createdAt,
          readAt: n.readAt ?? DateTime.utc(2026, 12, 15, 14),
          orderId: n.orderId,
        ),
    ];
  }
}
