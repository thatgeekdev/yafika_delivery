int _int(Object? v) => (v as num).toInt();

double? _double(Object? v) => v == null ? null : double.tryParse(v.toString());

DateTime _date(Object? v) => DateTime.parse(v.toString()).toUtc();

Map<String, Object?> _map(Object? v) =>
    v is Map ? v.map((k, value) => MapEntry(k.toString(), value)) : const {};

/// Online switch of the courier and whether a delivery is in progress.
class CourierStatus {
  const CourierStatus({required this.online, required this.hasActiveDelivery});

  final bool online;
  final bool hasActiveDelivery;

  factory CourierStatus.fromJson(Map<String, Object?> json) => CourierStatus(
    online: json['online'] == true,
    hasActiveDelivery: json['has_active_delivery'] == true,
  );
}

/// An offer to deliver an order. The exact address and the customer's phone
/// only come after accepting.
class CourierOffer {
  const CourierOffer({
    required this.id,
    required this.deliveryId,
    required this.expiresAt,
    required this.storeName,
    required this.storeAddress,
    required this.neighborhood,
    required this.distanceMetres,
    required this.courierAmountMinor,
    required this.currency,
    required this.paymentMethod,
    required this.collectCashMinor,
    this.collectScope = CollectScope.total,
  });

  final int id;
  final int deliveryId;
  final DateTime expiresAt;
  final String storeName;
  final String storeAddress;
  final String neighborhood;
  final int distanceMetres;
  final int courierAmountMinor;
  final String currency;
  final String paymentMethod;
  final int collectCashMinor;

  /// What the courier collects: the whole order, or only the delivery fee
  /// (the products were already paid to the store).
  final String collectScope;

  bool get isCash => paymentMethod == 'cash' || paymentMethod == 'direct';

  bool get collectsDeliveryOnly => collectScope == CollectScope.deliveryOnly;

  /// Whole seconds left at [now], never negative.
  int secondsLeft(DateTime now) {
    final left = expiresAt.difference(now.toUtc()).inSeconds;
    return left < 0 ? 0 : left;
  }

  factory CourierOffer.fromJson(Map<String, Object?> json) {
    final store = _map(json['store']);
    return CourierOffer(
      id: _int(json['id']),
      deliveryId: _int(json['delivery_id']),
      expiresAt: _date(json['expires_at']),
      storeName: store['name'].toString(),
      storeAddress: (store['address'] ?? '').toString(),
      neighborhood: (json['destination_neighborhood'] ?? '').toString(),
      distanceMetres: _int(json['distance_m'] ?? 0),
      courierAmountMinor: _int(json['courier_amount_minor']),
      currency: json['currency'].toString(),
      paymentMethod: json['payment_method'].toString(),
      collectCashMinor: _int(json['collect_cash_minor'] ?? 0),
      collectScope: json['collect_scope']?.toString() ?? CollectScope.total,
    );
  }
}

/// How much of the order the courier collects from the customer.
abstract final class CollectScope {
  static const String total = 'total';
  static const String deliveryOnly = 'delivery_only';
}

/// Where a delivery is in the courier's steps.
abstract final class DeliveryStep {
  static const String assigned = 'assigned';
  static const String atStore = 'at_store';
  static const String pickedUp = 'picked_up';
  static const String atDestination = 'at_destination';
  static const String delivered = 'delivered';
  static const String failed = 'failed';
}

/// The delivery the courier is doing now.
class ActiveDelivery {
  const ActiveDelivery({
    required this.id,
    required this.status,
    required this.orderNumber,
    required this.orderReady,
    required this.storeName,
    required this.storeAddress,
    required this.storeLatitude,
    required this.storeLongitude,
    required this.neighborhood,
    required this.referencePoint,
    required this.instructions,
    required this.destinationLatitude,
    required this.destinationLongitude,
    required this.customerName,
    required this.customerPhone,
    required this.courierAmountMinor,
    required this.collectCashMinor,
    required this.currency,
    this.collectScope = CollectScope.total,
  });

  final int id;
  final String status;
  final String orderNumber;

  /// The store marked the order ready, so it can be picked up.
  final bool orderReady;
  final String storeName;
  final String storeAddress;
  final double? storeLatitude;
  final double? storeLongitude;
  final String neighborhood;
  final String referencePoint;
  final String? instructions;
  final double? destinationLatitude;
  final double? destinationLongitude;
  final String? customerName;
  final String? customerPhone;
  final int courierAmountMinor;
  final int collectCashMinor;
  final String currency;

  /// `delivery_only` when the products were already paid to the store.
  final String collectScope;

  bool get collectsDeliveryOnly => collectScope == CollectScope.deliveryOnly;

  /// The order is already with the courier: the next place is the customer.
  bool get goingToCustomer =>
      status == DeliveryStep.pickedUp || status == DeliveryStep.atDestination;

  factory ActiveDelivery.fromJson(Map<String, Object?> json) {
    final order = _map(json['order']);
    final store = _map(json['store']);
    final destination = _map(json['destination']);
    final customer = json['customer'] is Map ? _map(json['customer']) : null;

    return ActiveDelivery(
      id: _int(json['id']),
      status: json['status'].toString(),
      orderNumber: order['number'].toString(),
      orderReady: order['ready'] == true,
      storeName: store['name'].toString(),
      storeAddress: (store['address'] ?? '').toString(),
      storeLatitude: _double(store['latitude']),
      storeLongitude: _double(store['longitude']),
      neighborhood: (destination['neighborhood'] ?? '').toString(),
      referencePoint: (destination['reference_point'] ?? '').toString(),
      instructions: destination['instructions']?.toString(),
      destinationLatitude: _double(destination['latitude']),
      destinationLongitude: _double(destination['longitude']),
      customerName: customer?['name']?.toString(),
      customerPhone: customer?['phone']?.toString(),
      courierAmountMinor: _int(json['courier_amount_minor']),
      collectCashMinor: _int(json['collect_cash_minor'] ?? 0),
      collectScope: json['collect_scope']?.toString() ?? CollectScope.total,
      currency: json['currency'].toString(),
    );
  }
}

class EarningsDay {
  const EarningsDay({
    required this.date,
    required this.deliveries,
    required this.amountMinor,
  });

  /// `yyyy-MM-dd`, already in Maputo time (the server decides the day).
  final String date;
  final int deliveries;
  final int amountMinor;

  factory EarningsDay.fromJson(Map<String, Object?> json) => EarningsDay(
    date: json['date'].toString(),
    deliveries: _int(json['deliveries']),
    amountMinor: _int(json['amount_minor']),
  );
}

class Earnings {
  const Earnings({
    required this.currency,
    required this.todayMinor,
    required this.weekMinor,
    required this.days,
  });

  final String currency;
  final int todayMinor;
  final int weekMinor;
  final List<EarningsDay> days;

  factory Earnings.fromJson(Map<String, Object?> json) => Earnings(
    currency: json['currency'].toString(),
    todayMinor: _int(json['today_minor']),
    weekMinor: _int(json['week_minor']),
    days: [
      if (json['days'] is List)
        for (final d in json['days'] as List)
          if (d is Map) EarningsDay.fromJson(_map(d)),
    ],
  );
}

/// Cash the courier holds and the limit, if the company set one.
class CashInfo {
  const CashInfo({required this.heldMinor, required this.limitMinor});

  final int heldMinor;
  final int? limitMinor;

  bool get overLimit => limitMinor != null && heldMinor >= limitMinor!;

  factory CashInfo.fromJson(Map<String, Object?> json) => CashInfo(
    heldMinor: _int(json['held_minor']),
    limitMinor: json['limit_minor'] == null ? null : _int(json['limit_minor']),
  );
}
