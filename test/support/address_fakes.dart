import 'package:yafika_delivery/core/location/location_service.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/features/address/data/address_repository.dart';

const casa = Address(
  id: 1,
  label: 'Casa',
  neighborhood: 'Macuti',
  referencePoint: 'Portão azul, perto da escola',
  latitude: -19.84,
  longitude: 34.85,
  isDefault: true,
);

const trabalho = Address(
  id: 2,
  label: 'Trabalho',
  neighborhood: 'Ponta Gea',
  referencePoint: 'Edifício do banco, 2.º andar',
  latitude: -19.83,
  longitude: 34.84,
  isDefault: false,
);

class FakeAddressRepository implements AddressRepository {
  FakeAddressRepository([List<Address>? initial])
    : items = [...(initial ?? const [casa, trabalho])];

  final List<Address> items;
  final List<NewAddress> created = [];
  final List<int> deleted = [];
  ApiException? createError;

  @override
  Future<List<Address>> list() async => [...items];

  @override
  Future<Address> create(NewAddress address) async {
    if (createError != null) throw createError!;
    created.add(address);
    final saved = Address(
      id: 100 + created.length,
      label: address.label,
      neighborhood: address.neighborhood,
      referencePoint: address.referencePoint,
      latitude: address.latitude,
      longitude: address.longitude,
      isDefault: items.isEmpty,
    );
    items.add(saved);
    return saved;
  }

  @override
  Future<Address> makeDefault(int id) async {
    final index = items.indexWhere((a) => a.id == id);
    final target = items[index];
    for (var i = 0; i < items.length; i++) {
      final a = items[i];
      items[i] = Address(
        id: a.id,
        label: a.label,
        neighborhood: a.neighborhood,
        referencePoint: a.referencePoint,
        latitude: a.latitude,
        longitude: a.longitude,
        isDefault: a.id == id,
      );
    }
    return target;
  }

  @override
  Future<void> delete(int id) async {
    deleted.add(id);
    items.removeWhere((a) => a.id == id);
  }
}

class FakeLocationService implements LocationService {
  FakeLocationService({this.point = const GeoPoint(-19.84, 34.85), this.error});

  final GeoPoint point;
  final LocationException? error;
  int calls = 0;

  @override
  Future<GeoPoint> current() async {
    calls++;
    if (error != null) throw error!;
    return point;
  }
}
