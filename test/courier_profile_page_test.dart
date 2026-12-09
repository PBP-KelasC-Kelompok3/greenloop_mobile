import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:greenloop_mobile/features/courier/presentation/courier_secondary_pages.dart';

import 'courier_test_support.dart';
import 'test_helpers.dart';

void main() {
  testWidgets('profil kurir menampilkan data akun dari service', (
    tester,
  ) async {
    final service = FakeCourierService(
      profileData: {
        'ok': true,
        'joined': '2026-01-02',
        'data': {
          'display_name': 'Rina Kurir',
          'full_name': 'Rina Kurir',
          'username': 'rina.kurir',
          'email': 'rina@example.test',
          'plate_number': 'B 1234 KZT',
          'vehicle_label': 'Pickup Bak',
          'vehicle_type': 'pickup_bak',
          'duty_label': 'Sedang Bertugas',
          'is_approved': true,
        },
      },
    );
    final authService = AuthService();

    await tester.pumpWidget(
      MaterialApp(
        home: CourierProfilePage(service: service, authService: authService),
      ),
    );
    await pumpFrames(tester);

    expect(find.text('Profil & Pengaturan'), findsOneWidget);
    expect(find.text('Rina Kurir'), findsOneWidget);
    expect(find.text('rina@example.test'), findsOneWidget);
    expect(find.text('Akun & Keamanan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
