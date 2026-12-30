import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:greenloop_mobile/features/consumer/presentation/consumer_shop_pages.dart';
import 'package:greenloop_mobile/features/mitra/data/mitra_shop_service.dart';
import 'package:greenloop_mobile/shared/theme/greenloop_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, Object?> _voucher(
  int id,
  String title,
  String kind, {
  int minimum = 0,
  bool available = true,
}) => {
  'id': id,
  'code': 'GLV-UJI0000$id',
  'title': title,
  'kind': kind,
  'value_label': 'Rp 20.000',
  'available': available,
  'minimum_subtotal': minimum,
};

void main() {
  late List<Map<String, dynamic>> previews;
  late List<Map<String, String>> orders;

  setUpAll(() async {
    final loader = FontLoader(GreenLoopTypography.fontFamily);
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      loader.addFont(rootBundle.load('assets/fonts/Poppins-$weight.ttf'));
    }
    await loader.load();
  });

  setUp(() {
    previews = [];
    orders = [];
  });

  AuthService auth({bool vouchersFail = false}) => AuthService(
    apiClient: ApiClient(
      client: MockClient((request) async {
        http.Response json(Object body, [int status = 200]) => http.Response(
          jsonEncode(body),
          status,
          headers: {'content-type': 'application/json'},
        );
        switch (request.url.path) {
          case '/api/auth/csrf/':
            return json({'csrf_token': 'uji'});
          case '/katalog/api/products/':
            return json({
              'products': [
                {
                  'id': 1,
                  'name': 'Sabun Batang Natural',
                  'category': 'Sabun Mandi',
                  'description': 'Sabun lembut.',
                  'price': 7500,
                  'stock': 20,
                  'weight_grams': 100,
                },
              ],
              'is_mitra': true,
            });
          case '/katalog/api/cart/':
            return json({'items': [], 'count': 0, 'subtotal': 0});
          case '/katalog/api/reviews/':
            return json({
              'reviews': [
                {
                  'id': 1,
                  'order_id': 'A',
                  'reviewer': 'Konsumen D***',
                  'product_ids': [1],
                  'rating': 5,
                  'comment': 'Lembut di kulit.',
                  'created_at': '2026-12-20T10:00:00+07:00',
                },
              ],
            });
          case '/api/rewards/':
            if (vouchersFail) return json({'detail': 'Gangguan'}, 500);
            return json({
              'owned_vouchers': [
                _voucher(1, 'Diskon Mitra', 'discount', minimum: 40000),
                _voucher(2, 'Potongan Ongkir', 'shipping'),
                _voucher(3, 'Diskon Partai', 'wholesale'),
                _voucher(4, 'Sudah Dipakai', 'discount', available: false),
              ],
            });
          case '/api/rewards/preview/':
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            previews.add(body);
            final shipping = body['shipping_cost'] as int;
            final isShipping = body['voucher_code'] == 'GLV-UJI00002';
            final goods = isShipping ? 0 : 20000;
            final off = isShipping ? shipping.clamp(0, 20000) : 0;
            return json({
              'voucher_title': isShipping ? 'Potongan Ongkir' : 'Diskon Mitra',
              'goods_discount': goods,
              'shipping_discount': off,
              'subtotal': body['subtotal'],
              'shipping_cost': shipping,
              'total_due': (body['subtotal'] as int) - goods + shipping - off,
            });
          case '/katalog/api/shipping/destinations/':
            return json({
              'destinations': [
                {'id': 1, 'label': 'PONDOK CINA, BEJI, DEPOK'},
              ],
            });
          case '/katalog/api/shipping/calculate/':
            return json({
              'options': [
                {
                  'courier_code': 'jnt',
                  'courier_name': 'J&T',
                  'service': 'EZ',
                  'cost': 9000,
                },
                {
                  'courier_code': 'jne',
                  'courier_name': 'JNE',
                  'service': 'YES',
                  'cost': 24000,
                },
              ],
            });
          case '/katalog/api/orders/create/':
            orders.add(Uri.splitQueryString(request.body));
            return json({'error': 'Berhenti di sini.'}, 400);
        }
        return json(<String, Object?>{});
      }),
    ),
  );

  Future<void> show(WidgetTester tester, Widget page, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: GreenLoopTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: GreenLoopMobileTextScaler(TextScaler.noScaling),
          ),
          child: child!,
        ),
        home: page,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> checkout(
    WidgetTester tester, {
    int subtotal = 45000,
    int count = 6,
    bool vouchersFail = false,
  }) => show(
    tester,
    ConsumerCheckoutPage(
      service: MitraShopService(auth(vouchersFail: vouchersFail)),
      cart: ShopCart(
        items: const [],
        count: count,
        subtotal: subtotal,
        weightGrams: 600,
      ),
      mitraCheckout: true,
    ),
    const Size(360, 3000),
  );

  Finder tileButton(String title, String label) => find.descendant(
    of: find.ancestor(
      of: find.textContaining(title),
      matching: find.byType(ListTile),
    ),
    matching: find.widgetWithText(TextButton, label),
  );

  bool enabled(WidgetTester tester, Finder button) =>
      tester.widget<TextButton>(button).onPressed != null;

  testWidgets('katalog Mitra menyebut harga grosir dan memuat ulasan', (
    tester,
  ) async {
    await show(
      tester,
      ConsumerCatalogPage(authService: auth(), mitraCheckout: true),
      const Size(360, 1000),
    );
    expect(find.textContaining('harga grosir khusus Mitra'), findsOneWidget);
    expect(find.textContaining('harga Konsumen'), findsNothing);

    await tester.tap(find.text('Sabun Batang Natural'));
    await tester.pumpAndSettle();
    expect(find.text('Harga khusus Mitra'), findsOneWidget);
    expect(find.text('Grosir'), findsOneWidget);
    expect(find.text('Ritel'), findsNothing);
    expect(find.text('Daftar sebagai Mitra'), findsNothing);
    expect(find.text('Lembut di kulit.'), findsOneWidget);
  });

  testWidgets('voucher Mitra memotong total dan ikut terkirim', (tester) async {
    await checkout(tester);
    expect(find.text('Voucher kamu'), findsOneWidget);
    expect(find.textContaining('Sudah Dipakai'), findsNothing);
    expect(enabled(tester, tileButton('Potongan Ongkir', 'Pakai')), isFalse);
    expect(enabled(tester, tileButton('Diskon Partai', 'Pakai')), isFalse);

    await tester.tap(tileButton('Diskon Mitra', 'Pakai'));
    await tester.pumpAndSettle();
    expect(previews.single['subtotal'], 45000);
    expect(find.text('-Rp 20.000'), findsOneWidget);
    expect(find.text('Rp 25.000'), findsNWidgets(2));

    await tester.tap(find.text('Ambil sendiri'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Nama penerima'),
      'Nadia',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'No. WhatsApp'),
      '081234567890',
    );
    await tester.tap(find.text('Pilih tanggal pengambilan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    expect(orders.single['voucher_code'], 'GLV-UJI00001');
  });

  testWidgets('potongan ongkir mengikuti kurir yang dipilih', (tester) async {
    await checkout(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'Cari kota/kecamatan tujuan'),
      'pondok cina',
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    await tester.tap(find.text('PONDOK CINA, BEJI, DEPOK').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('J&T EZ'));
    await tester.pumpAndSettle();
    await tester.tap(tileButton('Potongan Ongkir', 'Pakai'));
    await tester.pumpAndSettle();
    expect(find.text('-Rp 9.000'), findsOneWidget);
    expect(find.text('Rp 45.000'), findsNWidgets(3));

    await tester.tap(find.text('JNE YES'));
    await tester.pumpAndSettle();
    expect(previews.last['shipping_cost'], 24000);
    expect(find.text('-Rp 20.000'), findsOneWidget);
    expect(find.text('Rp 49.000'), findsNWidgets(2));

    // Voucher ongkir tidak boleh hangus percuma saat barang diambil sendiri.
    await tester.tap(find.text('Ambil sendiri'));
    await tester.pumpAndSettle();
    expect(find.text('Diskon ongkir'), findsNothing);
    expect(find.byTooltip('Hapus voucher'), findsNothing);
    expect(find.text('Hanya untuk pengiriman dengan kurir'), findsOneWidget);
  });

  testWidgets('syarat minimal belanja dan grosir mengikuti keranjang', (
    tester,
  ) async {
    await checkout(tester, subtotal: 30000, count: 24);
    expect(
      find.textContaining('Tambah belanja Rp 10.000 lagi'),
      findsOneWidget,
    );
    expect(enabled(tester, tileButton('Diskon Mitra', 'Pakai')), isFalse);
    await tester.tap(tileButton('Diskon Partai', 'Pakai'));
    await tester.pumpAndSettle();
    expect(previews.single['wholesale_order'], isTrue);
  });

  testWidgets('gagal memuat voucher bisa dicoba lagi', (tester) async {
    await checkout(tester, vouchersFail: true);
    expect(find.text('Voucher belum dapat dimuat. Coba lagi'), findsOneWidget);
  });
}
