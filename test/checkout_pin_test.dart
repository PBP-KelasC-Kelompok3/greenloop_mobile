import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:greenloop_mobile/features/mitra/data/mitra_shop_service.dart';
import 'package:greenloop_mobile/features/mitra/presentation/mitra_checkout_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

const _cart = ShopCart(items: [], count: 1, subtotal: 40000, weightGrams: 500);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final editAddress in [false, true]) {
    testWidgets(
      editAddress
          ? 'peta mengikuti kelurahan kalau alamat sudah diganti'
          : 'pin usaha tidak pindah saat kelurahan dipilih',
      (tester) async {
        final geocoded = <String>[];
        final auth = AuthService(
          apiClient: ApiClient(
            client: MockClient((request) async {
              final body = switch (request.url.path) {
                '/api/auth/profile/' => {
                  'user': {'id': 1, 'username': 'mitra'},
                  'role': 'mitra',
                  'mitra_profile': {
                    'pic_name': 'PIC Uji',
                    'phone_number': '+6281234567890',
                    'address_detail': 'Depok Town Square',
                    'latitude': -6.37,
                    'longitude': 106.83,
                  },
                },
                '/katalog/api/shipping/destinations/' => {
                  'destinations': [
                    {'id': 1, 'label': 'PONDOK CINA, BEJI, DEPOK'},
                  ],
                },
                '/katalog/api/shipping/geocode/' => () {
                  geocoded.add(request.url.queryParameters['q']!);
                  return {
                    'results': [
                      {'lat': '-6.36', 'lon': '106.83', 'label': 'Stasiun'},
                    ],
                  };
                }(),
                _ => <String, Object?>{},
              };
              return http.Response(jsonEncode(body), 200);
            }),
          ),
        );
        await auth.checkSession(force: true);

        tester.view.physicalSize = const Size(900, 4000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            home: MitraCheckoutPage(
              service: MitraShopService(auth),
              cart: _cart,
            ),
          ),
        );
        await pumpFrames(tester);
        expect(find.text('PIC Uji'), findsOneWidget);
        expect(find.text('081234567890'), findsOneWidget);

        if (editAddress) {
          await tester.enterText(
            find.widgetWithText(TextField, 'Depok Town Square'),
            'Alamat lain',
          );
        }
        await tester.enterText(
          find.widgetWithText(TextField, 'Cari kelurahan atau kecamatan'),
          'pondok cina',
        );
        await pumpFrames(tester);
        await tester.tap(find.text('PONDOK CINA, BEJI, DEPOK'));
        await pumpFrames(tester, count: 15);

        expect(geocoded, editAddress ? isNotEmpty : isEmpty);
      },
    );
  }
}
