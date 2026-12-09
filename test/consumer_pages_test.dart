import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:greenloop_mobile/features/consumer/presentation/consumer_profile_page.dart';
import 'package:greenloop_mobile/features/consumer/presentation/consumer_shop_pages.dart';
import 'package:greenloop_mobile/shared/theme/greenloop_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Future<void> _pump(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: GreenLoopTheme.light,
    home: Scaffold(body: page),
  ));
}

void main() {
  testWidgets('profil konsumen menampilkan aksi navigasi yang tersedia',
      (tester) async {
    var openedCatalog = false;
    await _pump(
      tester,
      ConsumerProfilePage(onOpenCatalog: () => openedCatalog = true),
    );

    expect(find.text('Profil'), findsOneWidget);
    expect(find.text('Katalog Produk'), findsOneWidget);
    await tester.ensureVisible(find.text('Katalog Produk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Katalog Produk'));
    expect(openedCatalog, isTrue);
  });

  testWidgets('riwayat konsumen menggunakan pesanan dari API', (tester) async {
    final client = MockClient((request) async {
      if (request.url.path == '/katalog/api/orders/') {
        return http.Response(
          jsonEncode({
            'results': [
              {
                'order_id': 'test-001',
                'status_code': 'DELIVERED',
                'payment_status_code': 'PAID',
                'fulfillment_method': 'courier',
                'amount': 81000,
                'created_at': '2026-12-08T10:00:00Z',
                'products': [
                  {'name': 'Sabun Cair', 'quantity': 1, 'unit_price': 81000},
                ],
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{}', 404);
    });
    final authService = AuthService(apiClient: ApiClient(client: client));

    await _pump(tester, ConsumerOrdersPage(authService: authService));
    await tester.pumpAndSettle();

    expect(find.text('Pesanan Saya'), findsOneWidget);
    expect(find.text('#GL-TEST-001'), findsOneWidget);
    expect(find.textContaining('Sabun Cair'), findsOneWidget);
  });
}
