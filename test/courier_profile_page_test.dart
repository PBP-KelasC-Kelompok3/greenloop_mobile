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

  testWidgets(
    'layar error profil kurir tetap menampilkan aksi akun seperti mitra',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: CourierProfilePage(
            service: _FailingProfileCourierService(),
            authService: AuthService(),
          ),
        ),
      );
      await pumpFrames(tester);

      expect(find.text('Keluar'), findsOneWidget);
      expect(find.text('Hapus Akun'), findsOneWidget);
      expect(find.text('Keluar dari akun'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('form kata sandi kembali bersih setelah berhasil diganti', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: CourierProfilePage(
          service: FakeCourierService(
            profileData: {
              'ok': true,
              'joined': '2026-01-02',
              'data': {'display_name': 'Rina Kurir', 'is_approved': true},
            },
          ),
          authService: AuthService(),
        ),
      ),
    );
    await pumpFrames(tester);
    await tester.tap(find.text('Ganti Kata Sandi').first);
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Zxcv9876!a');
    await tester.enterText(fields.at(1), 'Zxcv9876!a');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ganti Kata Sandi').last);
    await tester.pumpAndSettle();

    expect(find.text('Kata sandi berhasil diganti.'), findsOneWidget);
    expect(find.text('Kata sandi baru wajib diisi.'), findsNothing);
    expect(find.text('Konfirmasi kata sandi wajib diisi.'), findsNothing);
  });
}

class _FailingProfileCourierService extends FakeCourierService {
  @override
  Future<Map<String, dynamic>> fetchCourierProfile() async {
    throw StateError('simulated profile failure');
  }
}
