import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/network_providers.dart';
import 'courier_models.dart';

Map<String, Object?> _asMap(Object? v) =>
    (v as Map).map((k, value) => MapEntry(k.toString(), value));

class CourierRepository {
  CourierRepository(this._api);

  final ApiClient _api;

  Future<CourierStatus> status() async {
    final response = await _api.get('/courier/status');
    return CourierStatus.fromJson(response.dataAsMap);
  }

  Future<CourierStatus> setOnline(bool online) async {
    final response = await _api.post('/courier/status', data: {'online': online});
    return CourierStatus.fromJson(response.dataAsMap);
  }

  Future<void> sendLocation(double latitude, double longitude) async {
    await _api.post(
      '/courier/location',
      data: {'latitude': latitude, 'longitude': longitude},
    );
  }

  Future<List<CourierOffer>> offers() async {
    final data = (await _api.get('/courier/offers')).data;
    return [
      if (data is List)
        for (final o in data)
          if (o is Map) CourierOffer.fromJson(_asMap(o)),
    ];
  }

  Future<void> acceptOffer(int id) async {
    await _api.post('/courier/offers/$id/accept');
  }

  Future<void> declineOffer(int id) async {
    await _api.post('/courier/offers/$id/decline');
  }

  /// The delivery in progress, or null when there is none.
  Future<ActiveDelivery?> activeDelivery() async {
    final data = (await _api.get('/courier/deliveries/active')).data;
    return data is Map ? ActiveDelivery.fromJson(_asMap(data)) : null;
  }

  Future<void> arrivedAtStore(int id) async {
    await _api.post('/courier/deliveries/$id/arrived-store');
  }

  Future<void> pickedUp(int id) async {
    await _api.post('/courier/deliveries/$id/picked-up');
  }

  Future<void> arrivedAtDestination(int id) async {
    await _api.post('/courier/deliveries/$id/arrived-destination');
  }

  /// Confirms the delivery with the customer's 4-digit code.
  Future<void> complete(int id, String code) async {
    await _api.post('/courier/deliveries/$id/complete', data: {'code': code});
  }

  Future<void> fail(int id, String reason, {String? note}) async {
    await _api.post(
      '/courier/deliveries/$id/fail',
      data: {
        'reason': reason,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
  }

  Future<Earnings> earnings({int days = 14}) async {
    final response = await _api.get('/courier/earnings', query: {'days': days});
    return Earnings.fromJson(response.dataAsMap);
  }

  Future<CashInfo> cash() async {
    final response = await _api.get('/courier/cash');
    return CashInfo.fromJson(response.dataAsMap);
  }
}

final courierRepositoryProvider = Provider<CourierRepository>(
  (ref) => CourierRepository(ref.watch(apiClientProvider)),
);
