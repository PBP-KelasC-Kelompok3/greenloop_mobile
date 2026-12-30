import 'package:geolocator/geolocator.dart';

// Emulator Android selalu mulai dari kantor Google di Mountain View.
const double _emulatorLatitude = 37.422;
const double _emulatorLongitude = -122.084;
const double _emulatorRadiusMeters = 1000;

// Sama dengan pusat Kota Depok yang dipakai server untuk cuaca bawaan.
const double depokPlaceholderLatitude = -6.40;
const double depokPlaceholderLongitude = 106.82;

/// Ganti lokasi bawaan emulator dengan pusat Depok; lokasi lain tidak diubah.
///
/// Hanya untuk tampilan peta, rute, dan cuaca. Verifikasi pickup tetap harus
/// memakai posisi asli dari perangkat.
Position courierDisplayPosition(Position position) {
  final distance = Geolocator.distanceBetween(
    position.latitude,
    position.longitude,
    _emulatorLatitude,
    _emulatorLongitude,
  );
  if (distance > _emulatorRadiusMeters) return position;
  return Position(
    latitude: depokPlaceholderLatitude,
    longitude: depokPlaceholderLongitude,
    timestamp: position.timestamp,
    accuracy: position.accuracy,
    altitude: position.altitude,
    altitudeAccuracy: position.altitudeAccuracy,
    heading: position.heading,
    headingAccuracy: position.headingAccuracy,
    speed: position.speed,
    speedAccuracy: position.speedAccuracy,
    isMocked: position.isMocked,
  );
}

/// True bila posisi adalah pengganti dari [courierDisplayPosition].
bool isDepokPlaceholder(Position position) =>
    position.latitude == depokPlaceholderLatitude &&
    position.longitude == depokPlaceholderLongitude;
