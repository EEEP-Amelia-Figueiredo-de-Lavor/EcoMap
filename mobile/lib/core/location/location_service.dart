import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../map/geo.dart';

enum LocationStatus { granted, denied, deniedForever, serviceDisabled, failed }

class LocationResult {
  const LocationResult(this.status, [this.position]);

  final LocationStatus status;
  final GeoPoint? position;

  bool get ok => status == LocationStatus.granted && position != null;
}

/// Localização do aparelho. Pedida só quando o usuário abre o mapa; a posição
/// fica só na memória, para a consulta dos pontos.
abstract class LocationService {
  Future<LocationResult> current();
  Future<void> openSettings();
}

class GeolocatorLocationService implements LocationService {
  @override
  Future<LocationResult> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationResult(LocationStatus.serviceDisabled);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationResult(LocationStatus.deniedForever);
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        return const LocationResult(LocationStatus.denied);
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return LocationResult(
        LocationStatus.granted,
        GeoPoint(position.latitude, position.longitude),
      );
    } catch (_) {
      // Sem sinal ou tempo esgotado: tenta a última posição conhecida.
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) {
          return LocationResult(
            LocationStatus.granted,
            GeoPoint(last.latitude, last.longitude),
          );
        }
      } catch (_) {}
      return const LocationResult(LocationStatus.failed);
    }
  }

  @override
  Future<void> openSettings() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.deniedForever) {
        await Geolocator.openAppSettings();
      } else {
        await Geolocator.openLocationSettings();
      }
    } catch (_) {}
  }
}

final locationServiceProvider = Provider<LocationService>(
  (ref) => GeolocatorLocationService(),
);
