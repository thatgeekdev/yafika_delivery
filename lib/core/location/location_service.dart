import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;
}

/// Why the position could not be read, in words for the customer.
class LocationException implements Exception {
  const LocationException(this.message);

  final String message;

  @override
  String toString() => 'LocationException: $message';
}

abstract interface class LocationService {
  /// The current position, asking for permission if needed.
  Future<GeoPoint> current();
}

class GeolocatorLocationService implements LocationService {
  @override
  Future<GeoPoint> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationException(
        'A localização está desligada. Ligue-a nas definições do telemóvel.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw const LocationException(
        'Sem permissão para usar a localização. Pode escolher outra forma de indicar a morada.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(
        'A permissão de localização está bloqueada. Autorize-a nas definições da app.',
      );
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return GeoPoint(position.latitude, position.longitude);
    } on Exception {
      throw const LocationException(
        'Não foi possível obter a sua posição. Tente outra vez, de preferência ao ar livre.',
      );
    }
  }
}

final locationServiceProvider = Provider<LocationService>(
  (ref) => GeolocatorLocationService(),
);
