int _int(Object? v) => (v as num).toInt();

DateTime _date(Object? v) => DateTime.parse(v.toString()).toUtc();

List<String> _names(Object? options) {
  if (options is! List) return const [];
  return [
    for (final o in options)
      if (o is Map) o['name'].toString() else o.toString(),
  ];
}

/// A priced line, as confirmed by the server (quote or order).
class PricedItem {
  const PricedItem({
    required this.name,
    required this.quantity,
    required this.unitPriceMinor,
    required this.lineTotalMinor,
    this.optionNames = const [],
  });

  final String name;
  final int quantity;
  final int unitPriceMinor;
  final int lineTotalMinor;
  final List<String> optionNames;

  factory PricedItem.fromJson(Map<String, Object?> json) => PricedItem(
    name: json['name'].toString(),
    quantity: _int(json['quantity']),
    unitPriceMinor: _int(json['unit_price_minor']),
    lineTotalMinor: _int(json['line_total_minor']),
    optionNames: _names(json['options']),
  );
}

List<PricedItem> _items(Object? v) => [
  if (v is List)
    for (final i in v)
      if (i is Map) PricedItem.fromJson(i.map((k, v) => MapEntry(k.toString(), v))),
];

/// The official price of an order-to-be, valid for a few minutes.
class Quote {
  const Quote({
    required this.id,
    required this.storeId,
    required this.addressId,
    required this.currency,
    required this.items,
    required this.itemsSubtotalMinor,
    required this.deliveryFeeMinor,
    required this.distanceMetres,
    required this.totalMinor,
    required this.expiresAt,
  });

  final String id;
  final int storeId;
  final int addressId;
  final String currency;
  final List<PricedItem> items;
  final int itemsSubtotalMinor;
  final int deliveryFeeMinor;
  final int distanceMetres;
  final int totalMinor;
  final DateTime expiresAt;

  bool isExpiredAt(DateTime now) => !now.toUtc().isBefore(expiresAt);

  factory Quote.fromJson(Map<String, Object?> json) {
    final delivery = (json['delivery'] as Map).cast<String, Object?>();

    return Quote(
      id: json['id'].toString(),
      storeId: _int(json['store_id']),
      addressId: _int(json['address_id']),
      currency: json['currency']?.toString() ?? 'MZN',
      items: _items(json['items']),
      itemsSubtotalMinor: _int(json['items_subtotal_minor']),
      deliveryFeeMinor: _int(delivery['fee_minor']),
      distanceMetres: _int(delivery['distance_m'] ?? 0),
      totalMinor: _int(json['total_minor']),
      expiresAt: _date(json['expires_at']),
    );
  }
}

class TimelineEntry {
  const TimelineEntry({required this.status, required this.at, this.reason});

  final String status;
  final DateTime at;
  final String? reason;

  factory TimelineEntry.fromJson(Map<String, Object?> json) => TimelineEntry(
    status: json['status'].toString(),
    at: _date(json['at']),
    reason: json['reason'] as String?,
  );
}

class PaymentInfo {
  const PaymentInfo({required this.status, this.failureCode});

  final String status;
  final String? failureCode;

  factory PaymentInfo.fromJson(Map<String, Object?> json) => PaymentInfo(
    status: json['status'].toString(),
    failureCode: json['failure_code'] as String?,
  );
}

class Order {
  const Order({
    required this.id,
    required this.number,
    required this.status,
    required this.paymentStatus,
    required this.paymentMethod,
    required this.currency,
    required this.itemsSubtotalMinor,
    required this.deliveryFeeMinor,
    required this.totalMinor,
    required this.placedAt,
    this.storeName,
    this.items = const [],
    this.timeline = const [],
    this.notes,
    this.neighborhood,
    this.referencePoint,
    this.estimatedPrepMinutes,
    this.payment,
  });

  final int id;
  final String number;
  final String status;
  final String paymentStatus;
  final String paymentMethod;
  final String currency;
  final String? storeName;
  final List<PricedItem> items;
  final int itemsSubtotalMinor;
  final int deliveryFeeMinor;
  final int totalMinor;
  final DateTime placedAt;
  final List<TimelineEntry> timeline;
  final String? notes;
  final String? neighborhood;
  final String? referencePoint;
  final int? estimatedPrepMinutes;
  final PaymentInfo? payment;

  /// Still moving: the screen keeps refreshing it.
  bool get isActive => !const {'completed', 'cancelled', 'rejected'}.contains(status);

  /// The customer may cancel only until the store accepts.
  bool get canCancel => const {'awaiting_payment', 'pending_partner'}.contains(status);

  factory Order.fromJson(Map<String, Object?> json) {
    final store = json['store'];
    final destination = json['destination'];
    final timeline = json['timeline'];
    final payment = json['payment'];

    return Order(
      id: _int(json['id']),
      number: json['number'].toString(),
      status: json['status'].toString(),
      paymentStatus: json['payment_status']?.toString() ?? 'pending',
      paymentMethod: json['payment_method']?.toString() ?? 'cash',
      currency: json['currency']?.toString() ?? 'MZN',
      storeName: store is Map ? store['name']?.toString() : null,
      items: _items(json['items']),
      itemsSubtotalMinor: _int(json['items_subtotal_minor']),
      deliveryFeeMinor: _int(json['delivery_fee_minor']),
      totalMinor: _int(json['total_minor']),
      placedAt: _date(json['placed_at']),
      timeline: [
        if (timeline is List)
          for (final t in timeline)
            if (t is Map) TimelineEntry.fromJson(t.map((k, v) => MapEntry(k.toString(), v))),
      ],
      notes: json['notes'] as String?,
      neighborhood: destination is Map ? destination['neighborhood']?.toString() : null,
      referencePoint: destination is Map ? destination['reference_point']?.toString() : null,
      estimatedPrepMinutes: json['estimated_prep_minutes'] == null
          ? null
          : _int(json['estimated_prep_minutes']),
      payment: payment is Map
          ? PaymentInfo.fromJson(payment.map((k, v) => MapEntry(k.toString(), v)))
          : null,
    );
  }
}

/// Words for the customer; the app never shows the raw status code.
String orderStatusLabel(String status) => switch (status) {
  'awaiting_payment' => 'A aguardar pagamento',
  'pending_partner' => 'A aguardar a loja',
  'accepted' => 'Aceite pela loja',
  'rejected' => 'Recusado pela loja',
  'preparing' => 'Em preparação',
  'ready_for_pickup' => 'Pronto para recolha',
  'completed' => 'Entregue',
  'cancelled' => 'Cancelado',
  _ => 'Em curso',
};
