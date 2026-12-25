import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:greenloop_mobile/features/consumer/presentation/consumer_shop_pages.dart';
import 'package:greenloop_mobile/features/mitra/data/mitra_shop_service.dart';
import 'package:greenloop_mobile/features/mitra/presentation/mitra_orders_page.dart';
import 'package:greenloop_mobile/shared/theme/greenloop_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _json = {'content-type': 'application/json'};

/// Server tiruan dengan satu pesanan yang bisa dibatalkan.
class _FakeShop {
  _FakeShop({this.cancelStatus = 200});

  final int cancelStatus;
  var status = 'PENDING';
  var cancelCalls = 0;

  late final AuthService auth = AuthService(
    apiClient: ApiClient(client: MockClient(_handle)),
  );

  Future<http.Response> _handle(http.Request request) async {
    if (request.url.path == '/katalog/api/orders/') {
      return http.Response(
        jsonEncode([
          {
            'order_id': 'pesanan-1',
            'status_code': status,
            'payment_status_code': status == 'PENDING' ? 'PENDING' : 'FAILED',
            'fulfillment_method': 'self_pickup',
            'amount': 20000,
            'created_at': '2026-12-25T10:00:00Z',
            'snap_url': status == 'PENDING' ? 'https://example.test/bayar' : '',
            'products': [
              {'name': 'Sabun', 'quantity': 1, 'unit_price': 20000},
            ],
          },
        ]),
        200,
        headers: _json,
      );
    }
    if (request.url.path == '/katalog/api/orders/pesanan-1/cancel/') {
      cancelCalls++;
      if (cancelStatus == 200) status = 'CANCELLED';
      return http.Response('{}', cancelStatus, headers: _json);
    }
    if (request.url.path == '/katalog/api/orders/create/') {
      return http.Response(
        jsonEncode({
          'order_url': '/katalog/pesanan/pesanan-1/',
          'snap_url': '',
          'paid': true,
          'total_amount': 0,
        }),
        201,
        headers: _json,
      );
    }
    return http.Response(
      jsonEncode({'csrfToken': 'token', 'csrf_token': 'token'}),
      200,
      headers: _json,
    );
  }
}

Future<void> _pump(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(theme: GreenLoopTheme.light, home: Scaffold(body: page)),
  );
  await tester.pumpAndSettle();
}

/// Kartu pesanan mitra tertutup di awal; tombolnya baru ada setelah dibuka.
Future<void> _showOrderActions(WidgetTester tester) async {
  if (find.text('Batalkan pesanan').evaluate().isNotEmpty) return;
  await tester.tap(find.byType(InkWell).first);
  await tester.pumpAndSettle();
}

void main() {
  final pages = <String, Widget Function(AuthService)>{
    'konsumen': (auth) => ConsumerOrdersPage(authService: auth),
    'mitra': (auth) => MitraOrdersPage(service: MitraShopService(auth)),
  };

  for (final MapEntry(key: role, value: page) in pages.entries) {
    testWidgets('$role bisa membatalkan pesanan yang belum dibayar', (
      tester,
    ) async {
      final shop = _FakeShop();
      await _pump(tester, page(shop.auth));
      await _showOrderActions(tester);

      await tester.tap(find.text('Batalkan pesanan'));
      await tester.pumpAndSettle();
      expect(shop.cancelCalls, 0);
      await tester.tap(find.text('Ya, batalkan'));
      await tester.pumpAndSettle();

      expect(shop.cancelCalls, 1);
      expect(find.text('Pesanan dibatalkan.'), findsOneWidget);
      expect(find.text('Batalkan pesanan'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$role diberi tahu saat pembatalan gagal', (tester) async {
      final shop = _FakeShop(cancelStatus: 502);
      await _pump(tester, page(shop.auth));
      await _showOrderActions(tester);

      await tester.tap(find.text('Batalkan pesanan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ya, batalkan'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Pesanan belum bisa dibatalkan'),
        findsOneWidget,
      );
      await _showOrderActions(tester);
      expect(find.text('Batalkan pesanan'), findsOneWidget);
    });
  }

  test('checkout Rp0 diterima tanpa tautan pembayaran', () async {
    final result = await MitraShopService(_FakeShop().auth).checkout(
      recipient: 'Budi',
      phone: '081234567890',
      method: 'self_pickup',
      pickupDate: DateTime(2026, 12, 28),
      voucherCode: 'GLV-1',
    );

    expect(result.alreadyPaid, isTrue);
    expect(result.orderId, 'pesanan-1');
  });
}
