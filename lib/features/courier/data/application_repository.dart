import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/network_providers.dart';

/// The courier's own application, as the server reports it.
class CourierApplication {
  const CourierApplication({
    required this.status,
    required this.vehicleType,
    this.plate,
    this.rejectionReason,
  });

  /// `pending`, `approved` or `rejected`.
  final String status;
  final String vehicleType;
  final String? plate;
  final String? rejectionReason;

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';
  bool get isRejected => status == 'rejected';

  factory CourierApplication.fromJson(Map<String, Object?> json) => CourierApplication(
    status: json['status'].toString(),
    vehicleType: json['vehicle_type'].toString(),
    plate: json['plate']?.toString(),
    rejectionReason: json['rejection_reason']?.toString(),
  );
}

/// The vehicles the server accepts, with their labels. A bicycle has no plate.
const Map<String, String> courierVehicles = {
  'mota': 'Mota',
  'bicicleta': 'Bicicleta',
  'carro': 'Carro',
};

bool vehicleNeedsPlate(String vehicle) => vehicle != 'bicicleta';

class ApplicationRepository {
  ApplicationRepository(this._api);

  final ApiClient _api;

  /// The application, or null when none was sent yet.
  Future<CourierApplication?> fetch() async {
    try {
      final response = await _api.get('/courier/onboarding');
      return CourierApplication.fromJson(response.dataAsMap);
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  /// Sends the application with the two photos (files on the phone).
  Future<CourierApplication> submit({
    required String vehicleType,
    String? plate,
    required String documentPhotoPath,
    required String facePhotoPath,
  }) async {
    final form = FormData.fromMap({
      'vehicle_type': vehicleType,
      if (plate != null && plate.trim().isNotEmpty) 'plate': plate.trim(),
      'document_photo': await MultipartFile.fromFile(documentPhotoPath, filename: 'documento.jpg'),
      'face_photo': await MultipartFile.fromFile(facePhotoPath, filename: 'rosto.jpg'),
    });

    final response = await _api.post('/courier/onboarding', data: form);
    return CourierApplication.fromJson(response.dataAsMap);
  }
}

final applicationRepositoryProvider = Provider<ApplicationRepository>(
  (ref) => ApplicationRepository(ref.watch(apiClientProvider)),
);

final courierApplicationProvider = FutureProvider.autoDispose<CourierApplication?>(
  (ref) => ref.watch(applicationRepositoryProvider).fetch(),
);
