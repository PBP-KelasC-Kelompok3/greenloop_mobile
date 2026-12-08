import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/features/admin/presentation/admin_courier_verification_page.dart';
import 'package:greenloop_mobile/features/admin/presentation/admin_orders_page.dart';
import 'package:greenloop_mobile/features/admin/presentation/admin_products_page.dart';
import 'package:greenloop_mobile/features/admin/presentation/admin_profile_page.dart';
import 'package:greenloop_mobile/features/admin/presentation/admin_vouchers_page.dart';
import 'package:greenloop_mobile/features/admin/presentation/admin_widgets.dart';
import 'package:greenloop_mobile/features/auth/data/auth_models.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:greenloop_mobile/features/home/presentation/role_navigation_page.dart';
import 'package:greenloop_mobile/shared/theme/greenloop_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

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
  testWidgets('tab Admin membuka M21, M32, M34', (tester) async {
    await _pump(tester, const RoleNavigationPage(role: UserRole.admin));

    await tester.tap(find.text('Kurir'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminCourierVerificationPage), findsOneWidget);

    await tester.tap(find.text('Produk'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminProductsPage), findsOneWidget);

    await tester.tap(find.text('Pesanan'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminOrdersPage), findsOneWidget);
  });

  testWidgets('M21 menyetujui kurir memindahkannya ke Disetujui',
      (tester) async {
    await _pump(tester, const AdminCourierVerificationPage());

    expect(find.text('Admin · 2 pendaftar baru'), findsOneWidget);
    expect(find.text('Budi Santoso'), findsOneWidget);

    await tester.tap(find.text('Setujui').first);
    await tester.pumpAndSettle();

    expect(find.text('Admin · 1 pendaftar baru'), findsOneWidget);
    expect(find.text('Budi Santoso'), findsNothing);

    await tester.tap(find.text('Disetujui'));
    await tester.pumpAndSettle();
    expect(find.text('Budi Santoso'), findsOneWidget);
  });

  testWidgets('M32 mencari produk dan M33 menyimpan perubahan',
      (tester) async {
    await _pump(tester, const AdminProductsPage());

    expect(find.text('5 produk · tambah, ubah, hapus'), findsOneWidget);
    expect(find.text('B2C Rp 32.000 · B2B Rp 26.000'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'jeruk');
    await tester.pumpAndSettle();
    expect(find.text('Sabun Mandi Batang Jeruk'), findsOneWidget);
    expect(find.text('Refill Pouch 1L'), findsNothing);

    await tester.tap(find.byTooltip('Ubah'));
    await tester.pumpAndSettle();
    expect(find.text('Ubah Produk'), findsOneWidget);

    await tester.enterText(
        find.widgetWithText(TextField, '64'), '70');
    await tester.tap(find.text('Simpan Produk'));
    await tester.pumpAndSettle();

    expect(find.text('Stok 70 · 100 g'), findsOneWidget);
  });

  testWidgets('M34 memajukan status pesanan dan wajib isi resi',
      (tester) async {
    await _pump(tester, const AdminOrdersPage());

    expect(find.text('Dibayar 1'), findsOneWidget);
    await tester.tap(find.text('Lanjut ke Sedang Disiapkan'));
    await tester.pumpAndSettle();
    expect(find.text('Lanjut ke Dalam Pengiriman'), findsNWidgets(2));

    // Tanpa resi: tetap di Sedang Disiapkan.
    await tester.tap(find.text('Lanjut ke Dalam Pengiriman').first);
    await tester.pumpAndSettle();
    expect(find.text('Isi nomor resi sebelum mengirim.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'JNE0001');
    await tester.tap(find.text('Lanjut ke Dalam Pengiriman').first);
    await tester.pumpAndSettle();
    expect(find.text('Resi JNE0001'), findsOneWidget);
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
    await enterField('Nilai (label)', 'Rp50.000');
    await enterField('Biaya Poin', '900');
    await tester.tap(find.text('Simpan Voucher'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminVoucherFormPage), findsNothing);
    expect(createdPayload, isNotNull);
    expect(createdPayload, containsPair('code', 'diskon-50k'));
    expect(createdPayload, containsPair('value_label', 'Rp50.000'));
    expect(createdPayload, containsPair('points_cost', 900));

    expect(find.text('5 aktif · 1 diarsipkan'), findsOneWidget);
    expect(find.text('Diskon Rp50.000'), findsOneWidget);
    expect(find.text('Diskon · Khusus Mitra · 900 poin · 30 hari'), findsOneWidget);
  });
}
