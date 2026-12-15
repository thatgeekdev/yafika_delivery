import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/network_providers.dart';

class Address {
  const Address({
    required this.id,
    required this.label,
    required this.neighborhood,
    required this.referencePoint,
    required this.latitude,
    required this.longitude,
    required this.isDefault,
    this.instructions,
  });

  final int id;
  final String label;
  final String neighborhood;
  final String referencePoint;
  final String? instructions;
  final double latitude;
  final double longitude;
  final bool isDefault;

  /// One line for lists and the checkout.
  String get summary => '$neighborhood · $referencePoint';

  factory Address.fromJson(Map<String, Object?> json) => Address(
    id: (json['id'] as num).toInt(),
    label: json['label'].toString(),
    neighborhood: json['neighborhood'].toString(),
    referencePoint: json['reference_point'].toString(),
    instructions: json['instructions'] as String?,
    latitude: (json['latitude'] as num).toDouble(),
    longitude: (json['longitude'] as num).toDouble(),
    isDefault: json['is_default'] == true,
  );
}

/// What the form sends. The server decides if it is valid.
class NewAddress {
  const NewAddress({
    required this.label,
    required this.neighborhood,
    required this.referencePoint,
    required this.latitude,
    required this.longitude,
    this.instructions,
  });

  final String label;
  final String neighborhood;
  final String referencePoint;
  final String? instructions;
  final double latitude;
  final double longitude;

  Map<String, Object?> toJson() => {
    'label': label,
    'neighborhood': neighborhood,
    'reference_point': referencePoint,
    if (instructions != null && instructions!.isNotEmpty)
      'instructions': instructions,
    'latitude': latitude,
    'longitude': longitude,
  };
}

class AddressRepository {
  AddressRepository(this._api);

  final ApiClient _api;

  Future<List<Address>> list() async {
    final response = await _api.get('/me/addresses');
    final data = response.data;

    return [
      if (data is List)
        for (final item in data)
          if (item is Map)
            Address.fromJson(item.map((k, v) => MapEntry(k.toString(), v))),
    ];
  }

  Future<Address> create(NewAddress address) async {
    final response = await _api.post('/me/addresses', data: address.toJson());
    return Address.fromJson(response.dataAsMap);
  }

  Future<Address> makeDefault(int id) async {
    final response = await _api.patch('/me/addresses/$id', data: {'is_default': true});
    return Address.fromJson(response.dataAsMap);
  }

  Future<void> delete(int id) async {
    await _api.delete('/me/addresses/$id');
  }
}

final addressRepositoryProvider = Provider<AddressRepository>(
  (ref) => AddressRepository(ref.watch(apiClientProvider)),
);

final addressesProvider = FutureProvider.autoDispose<List<Address>>(
  (ref) => ref.watch(addressRepositoryProvider).list(),
);
