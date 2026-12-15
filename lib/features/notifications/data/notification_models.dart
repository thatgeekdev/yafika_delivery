DateTime _date(Object? v) => DateTime.parse(v.toString()).toUtc();

/// One entry of the notification centre.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.readAt,
    this.orderId,
  });

  final String id;
  final String type;
  final String title;
  final String body;
  final DateTime createdAt;
  final DateTime? readAt;

  /// Set for notifications about an order: tapping opens it.
  final int? orderId;

  bool get isRead => readAt != null;

  factory AppNotification.fromJson(Map<String, Object?> json) {
    final data = json['data'];
    final orderId = data is Map ? data['order_id'] : null;

    return AppNotification(
      id: json['id'].toString(),
      type: json['type'].toString(),
      title: json['title'].toString(),
      body: json['body'].toString(),
      createdAt: _date(json['created_at']),
      readAt: json['read_at'] == null ? null : _date(json['read_at']),
      orderId: orderId is num ? orderId.toInt() : null,
    );
  }
}

class NotificationPage {
  const NotificationPage({required this.items, required this.unreadCount});

  final List<AppNotification> items;
  final int unreadCount;
}
