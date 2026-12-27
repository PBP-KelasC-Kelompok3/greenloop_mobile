import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/dashboard_mitra_page.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:greenloop_mobile/features/mitra/presentation/mitra_pickup_history_page.dart';
import 'package:greenloop_mobile/features/mitra/presentation/mitra_shop_page.dart';
import 'package:greenloop_mobile/shared/theme/greenloop_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

const _pickup = {
  'id': 2,
  'waste_type': 'COFFEE_GROUNDS',
  'waste_type_label': 'Ampas Kopi',
  'estimated_weight': 5,
  'actual_weight': 4,
  'courier_name': 'Kurir Uji',
  'pickup_date': '2026-12-23',
  'pickup_time_slot': '10:00-12:00 WIB',
  'armada': 'Motor Box',
  'status': 'COMPLETED',
  'status_label': 'Completed',
  'points': 20,
};

Map<String, Object?> _product(int id, String name) => {
  'id': id,
  'name': name,
  'category': 'Sabun Cuci Tangan',
  'price': 45000,
  'stock': 5,
  'weight_grams': 500,
};

AuthService _auth({String status = 'COMPLETED'}) => AuthService(
  apiClient: ApiClient(
    client: MockClient(
      (request) async => switch (request.url.path) {
        '/api/pickups/' => _json({
          'results': [
            {..._pickup, 'status': status},
          ],
        }),
        '/katalog/api/products/' => _json({
          'products': [
            _product(1, 'Sabun Ecoenzyme Aroma Ocean Kemasan Isi Ulang Besar'),
            _product(2, 'Sabun'),
            _product(3, 'Sabun Batang'),
          ],
        }),
        _ => _json({}),
      },
    ),
  ),
);

http.Response _json(Object body) => http.Response(jsonEncode(body), 200);

/// Memasang halaman seperti di ponsel, dengan penskala teks yang sama
/// seperti GreenLoopApp.
Future<void> _pumpOnPhone(
  WidgetTester tester,
  Widget page, {
  required double width,
  required double systemTextScale,
}) async {
  tester.view.physicalSize = Size(width, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: GreenLoopTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: GreenLoopMobileTextScaler(
            TextScaler.linear(systemTextScale),
          ),
        ),
        child: child!,
      ),
      home: Scaffold(body: page),
    ),
  );
  await pumpFrames(tester);
}

void main() {
  // Font uji bawaan jauh lebih lebar daripada Poppins, jadi muat font aslinya.
  setUpAll(() async {
    final loader = FontLoader(GreenLoopTypography.fontFamily);
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      loader.addFont(rootBundle.load('assets/fonts/Poppins-$weight.ttf'));
    }
    await loader.load();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('penjemputan selesai tidak tampil sebagai aktif', (tester) async {
    await _pumpOnPhone(
      tester,
      DashboardMitraPage(authService: _auth()),
      width: 412,
      systemTextScale: 1,
    );
    expect(find.text('Kurir ditugaskan'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  // 412 = Medium Phone di emulator Android.
  for (final (width, scale) in [(412.0, 1.0), (360.0, 1.0), (412.0, 1.3)]) {
    group('lebar $width, skala teks $scale', () {
      testWidgets('kartu status di Beranda tidak terpotong', (tester) async {
        await _pumpOnPhone(
          tester,
          DashboardMitraPage(authService: _auth(status: 'EN_ROUTE')),
          width: width,
          systemTextScale: scale,
        );
        expect(find.text('Kurir ditugaskan'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('kartu status di Riwayat tidak terpotong', (tester) async {
        await _pumpOnPhone(
          tester,
          MitraPickupHistoryPage(authService: _auth()),
          width: width,
          systemTextScale: scale,
        );
        expect(find.text('Kurir ditugaskan'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('kartu produk Belanja tidak terpotong', (tester) async {
        await _pumpOnPhone(
          tester,
          MitraShopPage(authService: _auth()),
          width: width,
          systemTextScale: scale,
        );
        final buttons = find.text('Keranjang');
        expect(buttons, findsNWidgets(3));
        // Tombol sejajar walau panjang nama produk berbeda.
        expect(
          tester.getTopLeft(buttons.at(0)).dy,
          tester.getTopLeft(buttons.at(1)).dy,
        );
        expect(tester.takeException(), isNull);
      });
    });
  }
}
