import 'package:flutter_test/flutter_test.dart';
import 'package:yafika_delivery/features/order/data/order_models.dart';

void main() {
  test('the delivery carries the courier photo when the server sends one', () {
    final delivery = OrderDelivery.fromJson({
      'status': 'picked_up',
      'courier': {
        'name': 'Ana',
        'phone': '+258841111111',
        'avatar_url': 'http://api.test/media/3/abcdef123456',
        'vehicle': 'moto',
      },
    });

    expect(delivery.courierAvatarUrl, 'http://api.test/media/3/abcdef123456');
    expect(delivery.hasCourier, isTrue);
  });

  test('no photo when the courier has none', () {
    final delivery = OrderDelivery.fromJson({
      'status': 'picked_up',
      'courier': {'name': 'Ana', 'avatar_url': null},
    });

    expect(delivery.courierAvatarUrl, isNull);
  });
}
