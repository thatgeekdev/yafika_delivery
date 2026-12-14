import 'package:yafika_delivery/core/location/location_service.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/features/auth/data/auth_user.dart';
import 'package:yafika_delivery/features/courier/data/application_repository.dart';
import 'package:yafika_delivery/features/courier/data/courier_models.dart';
import 'package:yafika_delivery/features/courier/data/courier_repository.dart';
import 'package:yafika_delivery/features/courier/presentation/courier_providers.dart';
import 'package:yafika_delivery/features/courier/presentation/photo_picker.dart';

CourierOffer testOffer({
  int id = 5,
  DateTime? expiresAt,
  String paymentMethod = 'cash',
}) => CourierOffer(
  id: id,
  deliveryId: 31,
  expiresAt: expiresAt ?? DateTime.utc(2099),
  storeName: 'Pizzaria Beira',
  storeAddress: 'Av. Eduardo Mondlane 12',
  neighborhood: 'Macuti',
  distanceMetres: 2300,
  courierAmountMinor: 8000,
  currency: 'MZN',
  paymentMethod: paymentMethod,
  collectCashMinor: paymentMethod == 'cash' ? 105782 : 0,
);

ActiveDelivery testDelivery({
  String status = DeliveryStep.assigned,
  bool ready = false,
  int collectCashMinor = 105782,
}) => ActiveDelivery(
  id: 31,
  status: status,
  orderNumber: 'YF-000009',
  orderReady: ready,
  storeName: 'Pizzaria Beira',
  storeAddress: 'Av. Eduardo Mondlane 12',
  storeLatitude: -19.83,
  storeLongitude: 34.84,
  neighborhood: 'Macuti',
  referencePoint: 'Portão azul',
  instructions: 'Tocar à campainha',
  destinationLatitude: -19.84,
  destinationLongitude: 34.85,
  customerName: 'Maria Joaquina',
  customerPhone: '+258841234567',
  courierAmountMinor: 8000,
  collectCashMinor: collectCashMinor,
  currency: 'MZN',
);

class FakeCourierRepository implements CourierRepository {
  FakeCourierRepository({
    this.online = false,
    List<CourierOffer>? offers,
    this.active,
    this.cashInfo = const CashInfo(heldMinor: 0, limitMinor: null),
    this.earningsData,
  }) : offerList = offers ?? [];

  bool online;
  final List<CourierOffer> offerList;
  ActiveDelivery? active;
  CashInfo cashInfo;
  Earnings? earningsData;

  /// What the server would answer to the next write, to test error messages.
  ApiException? error;

  final List<String> calls = [];
  final List<({double lat, double lng})> locations = [];

  void _maybeFail() {
    final e = error;
    if (e != null) {
      error = null;
      throw e;
    }
  }

  @override
  Future<CourierStatus> status() async =>
      CourierStatus(online: online, hasActiveDelivery: active != null);

  @override
  Future<CourierStatus> setOnline(bool value) async {
    calls.add('online:$value');
    _maybeFail();
    online = value;
    return status();
  }

  @override
  Future<void> sendLocation(double latitude, double longitude) async {
    locations.add((lat: latitude, lng: longitude));
  }

  @override
  Future<List<CourierOffer>> offers() async => [...offerList];

  @override
  Future<void> acceptOffer(int id) async {
    calls.add('accept:$id');
    _maybeFail();
    offerList.removeWhere((o) => o.id == id);
    active = testDelivery();
  }

  @override
  Future<void> declineOffer(int id) async {
    calls.add('decline:$id');
    _maybeFail();
    offerList.removeWhere((o) => o.id == id);
  }

  @override
  Future<ActiveDelivery?> activeDelivery() async => active;

  void _move(String to) {
    final a = active!;
    active = testDelivery(status: to, ready: a.orderReady);
  }

  @override
  Future<void> arrivedAtStore(int id) async {
    calls.add('arrived-store:$id');
    _maybeFail();
    _move(DeliveryStep.atStore);
  }

  @override
  Future<void> pickedUp(int id) async {
    calls.add('picked-up:$id');
    _maybeFail();
    _move(DeliveryStep.pickedUp);
  }

  @override
  Future<void> arrivedAtDestination(int id) async {
    calls.add('arrived-destination:$id');
    _maybeFail();
    _move(DeliveryStep.atDestination);
  }

  @override
  Future<void> complete(int id, String code) async {
    calls.add('complete:$id:$code');
    _maybeFail();
    active = null;
  }

  @override
  Future<void> fail(int id, String reason, {String? note}) async {
    calls.add('fail:$id:$reason:${note ?? ''}');
    _maybeFail();
    active = null;
  }

  @override
  Future<Earnings> earnings({int days = 14}) async =>
      earningsData ??
      const Earnings(currency: 'MZN', todayMinor: 0, weekMinor: 0, days: []);

  @override
  Future<CashInfo> cash() async => cashInfo;
}

class FakeLocation implements LocationService {
  @override
  Future<GeoPoint> current() async => const GeoPoint(-19.84, 34.85);
}

class FakeMapLauncher implements MapLauncher {
  final List<({double lat, double lng})> opened = [];

  @override
  Future<bool> open(double latitude, double longitude, {String? label}) async {
    opened.add((lat: latitude, lng: longitude));
    return true;
  }
}

class FakePhoneLauncher implements PhoneLauncher {
  final List<String> called = [];

  @override
  Future<bool> call(String phone) async {
    called.add(phone);
    return true;
  }
}

/// An approved courier: the server gave the role when the application was approved.
const courierUser = AuthUser(
  id: 30,
  name: 'João Macuácua',
  phone: '+258851112233',
  status: 'active',
  roles: ['entregador'],
);

class FakeApplicationRepository implements ApplicationRepository {
  FakeApplicationRepository({this.application});

  CourierApplication? application;
  ApiException? submitError;
  ApiException? fetchError;

  final List<({String vehicle, String? plate, String document, String face})> submitted = [];

  @override
  Future<CourierApplication?> fetch() async {
    if (fetchError != null) throw fetchError!;
    return application;
  }

  @override
  Future<CourierApplication> submit({
    required String vehicleType,
    String? plate,
    required String documentPhotoPath,
    required String facePhotoPath,
  }) async {
    if (submitError != null) throw submitError!;
    submitted.add((vehicle: vehicleType, plate: plate, document: documentPhotoPath, face: facePhotoPath));
    application = CourierApplication(status: 'pending', vehicleType: vehicleType, plate: plate);
    return application!;
  }
}

class FakePhotoPicker implements PhotoPicker {
  FakePhotoPicker([List<String?>? paths]) : paths = paths ?? ['/tmp/doc.jpg', '/tmp/face.jpg'];

  final List<String?> paths;
  final List<PhotoSource> sources = [];

  @override
  Future<String?> pick(PhotoSource source) async {
    sources.add(source);
    return paths.isEmpty ? null : paths.removeAt(0);
  }
}
