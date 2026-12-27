import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/features/admin/presentation/admin_catalog_page.dart';
import 'package:greenloop_mobile/features/admin/presentation/admin_courier_page.dart';
import 'package:greenloop_mobile/features/admin/presentation/admin_orders_page.dart';
import 'package:greenloop_mobile/features/admin/presentation/admin_profile_page.dart';
import 'package:greenloop_mobile/features/admin/presentation/admin_vouchers_page.dart';
import 'package:greenloop_mobile/features/admin/presentation/admin_widgets.dart';
import 'package:greenloop_mobile/features/auth/data/auth_models.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:greenloop_mobile/features/home/presentation/role_navigation_page.dart';
import 'package:greenloop_mobile/shared/theme/greenloop_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Future<AuthService> _adminAuthService({
  List<Map<String, dynamic>> orders = const [],
}) async {
  final mutableOrders = orders
      .map((order) => Map<String, dynamic>.from(order))
      .toList();
  final client = MockClient((request) async {
    if (request.url.path == '/katalog/api/admin/orders/' &&
        request.method == 'GET') {
      return http.Response(
        jsonEncode({'results': mutableOrders}),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    if (request.url.path.startsWith('/katalog/api/admin/orders/') &&
        request.method == 'POST') {
      final orderId = request.url.path
          .split('/')
          .where((segment) => segment.isNotEmpty)
          .toList()[4];
      final order = mutableOrders.firstWhere(
        (row) => '${row['order_id']}' == orderId,
      );
      order.addAll(jsonDecode(request.body) as Map<String, dynamic>);
      return http.Response(
        jsonEncode({'detail': 'Status pesanan diperbarui.'}),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    final Object payload = switch ((request.url.path, request.method)) {
      ('/api/auth/csrf/', _) => {'csrf_token': 'test-csrf'},
      ('/api/auth/login/', _) => {
        'detail': 'Login berhasil.',
        'profile': {
          'user': {
            'id': 1,
            'username': 'admin_test',
            'email': 'admin@example.com',
            'first_name': 'Admin',
          },
          'role': 'admin',
        },
      },
      ('/api/admin/couriers/', _) => {'results': []},
      ('/katalog/api/products/', _) => {'products': []},
      _ => <String, Object>{},
    };
    return http.Response(
      jsonEncode(payload),
      200,
      headers: {'content-type': 'application/json'},
    );
  });
  final authService = AuthService(apiClient: ApiClient(client: client));
  await authService.login(username: 'admin_test', password: 'test-password');
  return authService;
}

Future<void> _pump(WidgetTester tester, Widget home) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(MaterialApp(
    theme: GreenLoopTheme.light,
    home: home is Scaffold ? home : Scaffold(body: home),
  ));
}

void main() {
  testWidgets('tab Admin membuka halaman yang terhubung ke API', (tester) async {
    final authService = await _adminAuthService();
    await _pump(
      tester,
      RoleNavigationPage(role: UserRole.admin, authService: authService),
    );

    await tester.tap(find.text('Kurir').last);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(AdminCourierPage), findsOneWidget);

    await tester.tap(find.text('Produk').last);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(AdminCatalogPage), findsOneWidget);

    await tester.tap(find.text('Pesanan').last);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(AdminOrdersPage), findsOneWidget);
  });

  testWidgets('pesanan batal tidak dihitung sebagai menunggu bayar', (
    tester,
  ) async {
    final authService = await _adminAuthService(
      orders: [
        for (final (id, status) in [('A', 'PENDING'), ('B', 'CANCELLED')])
          {
            'order_id': id,
            'payment_status': 'PENDING',
            'status': status,
            'fulfillment_method': 'courier',
            'amount': 90000,
            'items': <Map<String, Object?>>[],
          },
      ],
    );
    await _pump(tester, AdminOrdersPage(authService: authService));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('#GL-B'), findsOneWidget);
    // Kartu 'Pesanan aktif' dan 'Menunggu bayar' sama-sama 1.
    expect(find.text('1'), findsNWidgets(2));
  });

  testWidgets('halaman pesanan Admin menampilkan data dari API',
      (tester) async {
    final authService = await _adminAuthService(
      orders: [
        {
          'order_id': 'order-1',
          'username': 'konsumen',
          'buyer_name': 'Konsumen GreenLoop',
          'payment_status': 'PAID',
          'status': 'PAID',
          'fulfillment_method': 'courier',
          'amount': 90000,
          'items': [
            {'name': 'Sabun Cair', 'quantity': 3},
          ],
        },
      ],
    );

    await _pump(tester, AdminOrdersPage(authService: authService));
    for (var frame = 0;
        frame < 10 && find.text('#GL-ORDER-1').evaluate().isEmpty;
        frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('#GL-ORDER-1'), findsOneWidget);
    expect(find.textContaining('Sabun Cair'), findsOneWidget);
    expect(find.text('Mulai proses'), findsOneWidget);
  });

  // Alur perubahan status pesanan dari main dipertahankan bersama tes API di atas.
  testWidgets('M34 memajukan status pesanan dan wajib isi resi', (tester) async {
    final authService = await _adminAuthService(
      orders: [
        {
          'order_id': 'M34-1',
          'username': 'konsumen',
          'buyer_name': 'Konsumen GreenLoop',
          'payment_status': 'PAID',
          'status': 'PAID',
          'fulfillment_method': 'courier',
          'amount': 90000,
          'items': [
            {'name': 'Sabun Cair', 'quantity': 1},
          ],
        },
      ],
    );
    await _pump(tester, AdminOrdersPage(authService: authService));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('#GL-M34-1'), findsOneWidget);
    await tester.tap(find.text('Mulai proses'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Tandai sudah dikemas'));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Atur pengiriman & masukkan resi'), findsOneWidget);
    await tester.tap(find.text('Atur pengiriman & masukkan resi'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Simpan'));
    await tester.pump(const Duration(milliseconds: 300));

    // Resi kosong tidak memajukan status pesanan.
    expect(find.textContaining('Sudah dikemas'), findsOneWidget);
    expect(find.text('Atur pengiriman & masukkan resi'), findsOneWidget);

    await tester.tap(find.text('Atur pengiriman & masukkan resi'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField).last, 'SIM-GL-0001');
    await tester.tap(find.text('Simpan'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Resi: SIM-GL-0001'), findsOneWidget);
    expect(find.text('Simulasikan Terkirim (Mode Demo)'), findsOneWidget);
  });

  testWidgets('M37 membuka M35, lalu M36 menambah voucher', (tester) async {
    Map<String, dynamic> voucher({
      required int id,
      required String code,
      required String title,
      required String kind,
      required int pointsCost,
      required bool isActive,
      required int sortOrder,
    }) => {
      'id': id,
      'code': code,
      'title': title,
      'kind': kind,
      'value_label': 'Rp50.000',
      'points_cost': pointsCost,
      'description': 'Voucher untuk pengujian API.',
      'valid_days': 30,
      'is_active': isActive,
      'sort_order': sortOrder,
    };

    final vouchers = <Map<String, dynamic>>[
      voucher(
        id: 1,
        code: 'diskon-50k',
        title: 'Voucher Diskon',
        kind: 'discount',
        pointsCost: 850,
        isActive: true,
        sortOrder: 1,
      ),
      voucher(
        id: 2,
        code: 'gratis-ongkir',
        title: 'Voucher Gratis Ongkir',
        kind: 'shipping',
        pointsCost: 500,
        isActive: true,
        sortOrder: 2,
      ),
      voucher(
        id: 3,
        code: 'grosir-hemat',
        title: 'Voucher Grosir',
        kind: 'wholesale',
        pointsCost: 700,
        isActive: true,
        sortOrder: 3,
      ),
      voucher(
        id: 4,
        code: 'diskon-mitra',
        title: 'Voucher Mitra',
        kind: 'discount',
        pointsCost: 600,
        isActive: true,
        sortOrder: 4,
      ),
      voucher(
        id: 5,
        code: 'diskon-arsip',
        title: 'Voucher Diarsipkan',
        kind: 'discount',
        pointsCost: 400,
        isActive: false,
        sortOrder: 5,
      ),
    ];
    Map<String, dynamic>? createdPayload;
    final client = MockClient((request) async {
      if (request.url.path == '/api/auth/csrf/' &&
          request.method == 'GET') {
        return http.Response(
          jsonEncode({'csrf_token': 'test-csrf-token'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path != '/api/rewards/admin/vouchers/') {
        return http.Response('{}', 404);
      }
      if (request.method == 'GET') {
        return http.Response(
          jsonEncode({'results': vouchers}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.method == 'POST') {
        createdPayload =
            jsonDecode(request.body) as Map<String, dynamic>;
        final createdVoucher = <String, dynamic>{
          'id': 6,
          'code': createdPayload!['code'],
          'title': createdPayload!['title'],
          'kind': createdPayload!['kind'],
          'min_tier': createdPayload!['min_tier'],
          'value_label': createdPayload!['value_label'],
          'points_cost': createdPayload!['points_cost'],
          'description': createdPayload!['description'],
          'valid_days': createdPayload!['valid_days'],
          'is_active': createdPayload!['is_active'],
          'sort_order': createdPayload!['sort_order'],
        };
        vouchers.add(createdVoucher);
        return http.Response(
          jsonEncode(createdVoucher),
          201,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{}', 405);
    });
    final authService = AuthService(apiClient: ApiClient(client: client));

    await _pump(
      tester,
      AdminProfilePage(authService: authService),
    );

    expect(find.text('Admin GreenLoop'), findsOneWidget);
    expect(find.text('Kota Depok'), findsOneWidget);

    await tester.tap(find.text('Voucher Reward'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminVouchersPage), findsOneWidget);
    expect(find.text('Voucher Diskon'), findsOneWidget);
    expect(find.text('4 aktif · 1 diarsipkan'), findsOneWidget);

    await tester.tap(find.text('Tambah Voucher'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminVoucherFormPage), findsOneWidget);

    Future<void> enterField(String label, String value) async {
      final field = find.descendant(
        of: find.widgetWithText(AdminFormField, label),
        matching: find.byType(TextField),
      );
      await tester.enterText(field, value);
    }

    await enterField('Judul Voucher', 'Diskon Rp50.000');
    await enterField('Nilai potongan', 'Rp50.000');
    await enterField('Biaya Poin Mitra', '900');
    await tester.ensureVisible(find.text('Gold+'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gold+'));
    await tester.pump();
    await tester.tap(find.text('Simpan Voucher'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminVoucherFormPage), findsNothing);
    expect(createdPayload, isNotNull);
    expect(createdPayload, containsPair('code', 'diskon-50k'));
    expect(createdPayload, containsPair('value_label', 'Rp50.000'));
    expect(createdPayload, containsPair('points_cost', 900));
    expect(createdPayload, containsPair('min_tier', 'Gold'));

    expect(find.text('5 aktif · 1 diarsipkan'), findsOneWidget);
    expect(find.text('Diskon Rp 50.000'), findsOneWidget);
    expect(find.text('Diskon · Khusus Mitra · Level Gold+ · 900 poin · 30 hari'), findsOneWidget);
  });
}
