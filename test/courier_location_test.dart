import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:greenloop_mobile/features/auth/data/auth_models.dart';
import 'package:greenloop_mobile/features/courier/data/courier_location.dart';
import 'package:greenloop_mobile/features/courier/presentation/courier_page.dart';
import 'package:greenloop_mobile/features/home/presentation/role_navigation_page.dart';
import 'package:http/http.dart' as http;

import 'courier_test_support.dart';
import 'test_helpers.dart';

Position _position(double latitude, double longitude) => Position(
  latitude: latitude,
  longitude: longitude,
  timestamp: DateTime(2026, 12, 28),
  accuracy: 5,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

class _FakeGeolocator extends GeolocatorPlatform {
  _FakeGeolocator(this.position);

  final Position position;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async => position;

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      Stream.value(position);
}

void main() {
  // Koordinat yang dikirim halaman ke server untuk rute dan cuaca.
  Future<Set<String>> sentCoordinates(
    WidgetTester tester,
    CourierPageMode mode,
    Position device,
  ) async {
    final original = GeolocatorPlatform.instance;
    GeolocatorPlatform.instance = _FakeGeolocator(device);
    addTearDown(() => GeolocatorPlatform.instance = original);
    final requests = <http.Request>[];
    await tester.pumpWidget(
      MaterialApp(
        home: CourierDashboardPage(
          authService: testCourierAuthService(requests: requests),
          mode: mode,
        ),
      ),
    );
    await pumpFrames(tester, count: 12);
    expect(tester.takeException(), isNull);
    return {
      for (final request in requests)
        if (request.url.queryParameters['lat'] case final lat?)
          '$lat,${request.url.queryParameters['lng']}',
    };
  }

  for (final mode in [CourierPageMode.dashboard, CourierPageMode.route]) {
    testWidgets('${mode.name}: emulator memakai Depok, HP memakai lokasinya', (
      tester,
    ) async {
      expect(
        await sentCoordinates(tester, mode, _position(37.4219983, -122.084)),
        {'-6.4,106.82'},
      );
      await tester.pumpWidget(const SizedBox());
      expect(
        await sentCoordinates(tester, mode, _position(-6.9175, 107.6191)),
        {'-6.9175,107.6191'},
      );
    });
  }

  testWidgets('membuka Rute dari tab lain membaca lokasi lagi', (tester) async {
    final original = GeolocatorPlatform.instance;
    GeolocatorPlatform.instance = _FakeGeolocator(_position(-6.9175, 107.6191));
    addTearDown(() => GeolocatorPlatform.instance = original);
    final requests = <http.Request>[];
    final authService = testCourierAuthService(requests: requests);
    await authService.fetchProfile();
    await tester.pumpWidget(
      MaterialApp(
        home: RoleNavigationPage(
          role: UserRole.courier,
          authService: authService,
        ),
      ),
    );
    await pumpFrames(tester, count: 12);

    // Rekap tidak memuat rencana rute, jadi Rute wajib memuatnya sendiri.
    for (final from in ['Dashboard', 'Rekap']) {
      await tester.tap(find.text(from).last);
      await pumpFrames(tester, count: 12);
      requests.clear();
      await tester.tap(find.text('Rute').last);
      await pumpFrames(tester, count: 12);
      expect(
        requests.where(
          (request) =>
              request.url.path == '/api/courier/route/data/' &&
              request.url.queryParameters['lat'] == '-6.9175',
        ),
        isNotEmpty,
        reason: 'dari $from',
      );
      expect(find.text('Rute Hari Ini'), findsOneWidget);
    }
  });

  test('lokasi bawaan emulator diganti pusat Depok', () {
    for (final device in [
      _position(37.4219983, -122.084),
      _position(37.4220936, -122.083922),
    ]) {
      final shown = courierDisplayPosition(device);
      expect(shown.latitude, depokPlaceholderLatitude);
      expect(shown.longitude, depokPlaceholderLongitude);
      expect(isDepokPlaceholder(shown), isTrue);
    }
  });

  test('lokasi perangkat lain tidak diubah, termasuk di luar Depok', () {
    for (final device in [
      _position(-6.3627, 106.82715),
      _position(-6.9175, 107.6191),
      _position(37.7749, -122.4194),
    ]) {
      expect(courierDisplayPosition(device), same(device));
      expect(isDepokPlaceholder(device), isFalse);
    }
  });
}
