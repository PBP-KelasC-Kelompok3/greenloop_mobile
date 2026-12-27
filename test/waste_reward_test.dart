import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/core/network/session_cookie_store.dart';
import 'package:greenloop_mobile/core/widgets/greenloop_widgets.dart';
import 'package:greenloop_mobile/features/auth/data/auth_models.dart';
import 'package:greenloop_mobile/features/home/presentation/role_navigation_page.dart';
import 'package:greenloop_mobile/features/waste_reward/data/reward_cache.dart';
import 'package:greenloop_mobile/features/waste_reward/data/reward_service.dart';
import 'package:greenloop_mobile/features/waste_reward/presentation/waste_reward_page.dart';
import 'package:greenloop_mobile/features/waste_reward/presentation/widgets/owned_voucher_card.dart';
import 'package:greenloop_mobile/features/waste_reward/presentation/widgets/reward_visuals.dart';
import 'package:greenloop_mobile/features/waste_reward/presentation/widgets/voucher_check_sheet.dart';
import 'package:greenloop_mobile/shared/theme/greenloop_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _voucher(
  int id,
  String title,
  String kind,
  String value,
  int cost,
) => {
  'id': id,
  'code': 'voucher-$id',
  'title': title,
  'kind': kind,
  'value_label': value,
  'points_cost': cost,
  'description': '',
  'valid_days': 30,
  'can_redeem': true,
};

Map<String, dynamic> _summary({
  int balance = 2430,
  List<Map<String, dynamic>>? owned,
  List<Map<String, dynamic>>? transactions,
}) => {
  'balance': balance,
  'points_per_kg': 5,
  'membership_tier': 'Silver',
  'vouchers': [
    _voucher(1, 'Diskon Rp10.000', 'discount', 'Rp 10.000', 200),
    _voucher(
      2,
      'Gratis Ongkir s.d. Rp15.000',
      'shipping',
      's.d. Rp 15.000',
      300,
    ),
    _voucher(4, 'Diskon Grosir B2B 15%', 'wholesale', '15%', 3000),
  ],
  'owned_vouchers':
      owned ??
      [
        {
          'id': 7,
          'code': 'GLV-8FQ2ABCD',
          'title': 'Diskon Rp10.000',
          'value_label': 'Rp 10.000',
          'kind': 'discount',
          'points_spent': 200,
          'acquired_at': '2026-11-25T10:00:00',
          'expires_at': '2026-12-25T10:00:00',
          'used_at': null,
          'available': true,
        },
        {
          'id': 6,
          'code': 'GLV-USED0001',
          'title': 'Diskon Rp25.000',
          'value_label': 'Rp 25.000',
          'kind': 'discount',
          'points_spent': 450,
          'acquired_at': '2026-10-01T10:00:00',
          'expires_at': '2026-10-31T10:00:00',
          'used_at': '2026-10-05T10:00:00',
          'available': false,
        },
      ],
  'transactions':
      transactions ??
      [
        {
          'id': 3,
          'kind': 'pickup',
          'points_delta': 176,
          'balance_after': 2430,
          'weight_kg': '35.2',
          'description': 'Setoran PK-0931 · 35,2 kg',
          'created_at': '2026-09-26T09:00:00',
        },
        {
          'id': 2,
          'kind': 'redemption',
          'points_delta': -200,
          'balance_after': 2254,
          'weight_kg': null,
          'description': 'Tukar voucher Rp 10.000',
          'created_at': '2026-09-25T10:00:00',
        },
        {
          'id': 1,
          'kind': 'pickup',
          'points_delta': 240,
          'balance_after': 2454,
          'weight_kg': '48.0',
          'description': 'Setoran PK-0927 · 48,0 kg',
          'created_at': '2026-09-12T09:00:00',
        },
      ],
};

/// Backend tiruan: menyimpan request dan bisa diatur respons tiap endpoint.
class _FakeRewardBackend {
  Map<String, dynamic> summary = _summary();
  http.Response Function(int voucherId)? onRedeem;
  bool failSummary = false;

  /// Gagal karena koneksi (bukan respons error dari server).
  bool failWithNetwork = false;
  final redeemCalls = <int>[];
  final historyPages = <String>[];

  /// Respons /api/rewards/vouchers/check/ per kode: (status HTTP, body).
  Map<String, (int, Map<String, dynamic>)> checkResponses = {};
  final checkedCodes = <String>[];

  /// Respons /api/rewards/transactions/ per nomor halaman.
  Map<String, Map<String, dynamic>> historyResponses = {};

  /// Bila diisi, respons dashboard ditahan sampai completer ini selesai.
  Completer<void>? summaryGate;

  /// Bila diisi, respons redeem ditahan sampai completer ini selesai.
  Completer<void>? redeemGate;
  int summaryCalls = 0;

  RewardService get service => RewardService(
    ApiClient(
      baseUrl: 'http://localhost:8000',
      cookieStore: MemorySessionCookieStore(),
      client: MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/auth/csrf/') return _json({'csrf_token': 'csrf'});
        if (path == '/api/rewards/') {
          summaryCalls++;
          await summaryGate?.future;
          if (failSummary && failWithNetwork) {
            throw http.ClientException('offline');
          }
          return failSummary
              ? _json({'detail': 'Server sedang sibuk.'}, 503)
              : _json(summary);
        }
        if (path == '/api/rewards/vouchers/check/') {
          final code = request.url.queryParameters['code'] ?? '';
          checkedCodes.add(code);
          final (status, body) =
              checkResponses[code] ??
              (404, {'detail': 'Kode voucher tidak ditemukan di akun kamu.'});
          return _json(body, status);
        }
        if (path == '/api/rewards/transactions/') {
          final page = request.url.queryParameters['page'] ?? '1';
          historyPages.add(page);
          final body = historyResponses[page];
          return body == null
              ? _json({'detail': 'Tidak ada.'}, 404)
              : _json(body);
        }
        final match = RegExp(r'^/api/rewards/redeem/(\d+)/$').firstMatch(path);
        if (match != null && request.method == 'POST') {
          final id = int.parse(match.group(1)!);
          redeemCalls.add(id);
          await redeemGate?.future;
          return onRedeem!(id);
        }
        return http.Response('Not Found', 404);
      }),
    ),
  );
}

/// Gulir halaman reward sampai [finder] terlihat (seksi riwayat ada di bawah).
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find
        .descendant(
          of: find.byKey(const Key('reward-scroll')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpReward(
  WidgetTester tester,
  _FakeRewardBackend backend, {
  VoidCallback? onOpenCatalog,
  RewardCache? cache,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: GreenLoopTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: WasteRewardPage(
          service: backend.service,
          cache: cache ?? MemoryRewardCache(),
          onOpenCatalog: onOpenCatalog,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'M07 menampilkan saldo, katalog voucher, dan riwayat dari server',
    (tester) async {
      final backend = _FakeRewardBackend();
      await _pumpReward(tester, backend);

      expect(find.text('Waste & Reward'), findsOneWidget);
      expect(find.text('1 kg terverifikasi = 5 Waste Points'), findsOneWidget);
      expect(find.text('2.430'), findsOneWidget);
      expect(find.text('Level Silver'), findsOneWidget);
      expect(find.text('Berlaku 30 hari'), findsOneWidget);
      // Server belum mengirim membership: level dihitung dari saldo.
      expect(find.text('570 poin lagi ke Gold'), findsOneWidget);
      expect(find.text('Rp 10.000'), findsOneWidget);
      expect(find.text('Diskon Grosir B2B'), findsOneWidget);

      expect(find.text('GLV-8FQ2ABCD'), findsOneWidget);
      expect(find.text('Aktif'), findsOneWidget);
      expect(find.text('Terpakai'), findsOneWidget);

      await _scrollTo(tester, find.text('Setoran PK-0931 · 35,2 kg'));
      expect(find.text('Setoran PK-0931 · 35,2 kg'), findsOneWidget);
      expect(find.text('+176'), findsOneWidget);
      expect(find.text('26 Sep'), findsOneWidget);
      // Riwayat ringkas menampilkan dua entri terbaru.
      expect(find.text('Setoran PK-0927 · 48,0 kg'), findsNothing);
      await tester.tap(find.text('Lihat semua'));
      await tester.pumpAndSettle();
      expect(find.text('Setoran PK-0927 · 48,0 kg'), findsOneWidget);
    },
  );

  testWidgets('memakai membership dari server bila tersedia', (tester) async {
    final backend = _FakeRewardBackend()
      ..summary = {
        ..._summary(balance: 6200),
        'membership': {
          'tier': 'Platinum',
          'next_tier': 'Platinum',
          'next_threshold': 5000,
          'points_to_next': 0,
          'progress': 100,
          'is_max_level': true,
        },
      };
    await _pumpReward(tester, backend);

    expect(find.text('Level Platinum'), findsOneWidget);
    expect(find.text('Level tertinggi tercapai'), findsOneWidget);
  });

  testWidgets('benefit level dan voucher terkunci tampil dari server', (
    tester,
  ) async {
    final summary = _summary()
      ..['points_per_kg'] = 6
      ..['tier_benefits'] = [
        for (final (tier, threshold, rate) in const [
          ('Bronze', 0, 5),
          ('Silver', 1000, 6),
          ('Gold', 3000, 7),
          ('Platinum', 5000, 8),
        ])
          {'tier': tier, 'threshold': threshold, 'points_per_kg': rate},
      ]
      ..['vouchers'] = [
        _voucher(8, 'Umum', 'discount', 'Rp 10.000', 100),
        {
          ..._voucher(9, 'Khusus Gold', 'discount', 'Rp 50.000', 100),
          'min_tier': 'Gold',
          'tier_locked': true,
          'can_redeem': false,
        },
      ];
    final backend = _FakeRewardBackend()..summary = summary;
    await _pumpReward(tester, backend);

    expect(find.text('1 kg terverifikasi = 6 Waste Points'), findsOneWidget);
    expect(find.text('Benefit Tiap Level'), findsOneWidget);
    expect(find.text('Levelmu'), findsOneWidget);
    expect(find.text('Gold ke atas'), findsOneWidget);

    // Kartu tanpa label level ikut setinggi tetangganya; garis sobekannya
    // tetap sejajar dan menempel di bagian bawah tiket.
    final dividers = find.descendant(
      of: find.byKey(const Key('voucher-catalog')),
      matching: find.byType(DashedDivider),
    );
    expect(dividers, findsNWidgets(2));
    expect(
      tester.getTopLeft(dividers.first).dy,
      tester.getTopLeft(dividers.last).dy,
    );

    // Poin cukup (2.430), tetapi level belum: tombol tidak membuka konfirmasi.
    await _scrollTo(tester, find.text('Terkunci'));
    await tester.tap(find.text('Terkunci'));
    await tester.pumpAndSettle();
    expect(find.text('Tukar Voucher?'), findsNothing);
    expect(backend.redeemCalls, isEmpty);
  });

  testWidgets('tukar voucher memakai kode dari server dan membuka M24', (
    tester,
  ) async {
    final backend = _FakeRewardBackend()
      ..onRedeem = (id) => _json({
        'detail': 'Voucher berhasil ditukar.',
        'balance': 2230,
        'voucher': {
          'id': 8,
          'code': 'GLV-SERVER01',
          'title': 'Diskon Rp10.000',
          'value_label': 'Rp 10.000',
          'kind': 'discount',
          'points_spent': 200,
          'acquired_at': '2026-11-18T10:00:00',
          'expires_at': '2026-12-18T10:00:00',
          'used_at': null,
          'available': true,
        },
      }, 201);
    var openedCatalog = false;
    await _pumpReward(
      tester,
      backend,
      onOpenCatalog: () => openedCatalog = true,
    );
    // Setelah tukar, sinkronisasi ulang mengembalikan data terbaru server.
    backend.summary = _summary(balance: 2230);

    await tester.tap(find.text('Tukar').first);
    await tester.pumpAndSettle();

    // Langkah konfirmasi: rincian poin sebelum dan sesudah, belum ke server.
    expect(find.text('Tukar Voucher?'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('confirm-remaining'))).data,
      '2.230 poin',
    );
    expect(backend.redeemCalls, isEmpty);
    await tester.tap(find.byKey(const Key('confirm-redeem')));
    await tester.pumpAndSettle();

    expect(backend.redeemCalls, [1]);
    expect(find.text('Voucher Berhasil Ditukar!'), findsOneWidget);
    expect(find.text('−200 poin'), findsOneWidget);
    expect(
      find.text('Berlaku s.d. 18 Des 2026 · Sisa saldo 2.230 poin'),
      findsOneWidget,
    );
    final code = tester.widget<Text>(find.byKey(const Key('redeemed-code')));
    expect(code.data, 'GLV-SERVER01');

    await tester.tap(find.text('Pakai di Katalog'));
    await tester.pumpAndSettle();

    expect(openedCatalog, isTrue);
    expect(find.text('2.230'), findsOneWidget);
    expect(backend.summaryCalls, 2);
  });

  testWidgets('voucher yang poinnya tidak cukup tidak memanggil server', (
    tester,
  ) async {
    final backend = _FakeRewardBackend()..onRedeem = (_) => _json({}, 500);
    await _pumpReward(tester, backend);

    await tester.drag(
      find.byKey(const Key('voucher-catalog')),
      const Offset(-600, 0),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tukar').last);
    await tester.pumpAndSettle();

    expect(backend.redeemCalls, isEmpty);
    expect(find.text('Tukar Voucher?'), findsNothing);
    expect(find.text('Voucher Berhasil Ditukar!'), findsNothing);
  });

  testWidgets('penolakan server ditampilkan dan data dimuat ulang', (
    tester,
  ) async {
    final backend = _FakeRewardBackend()
      ..onRedeem = (_) => _json({
        'detail': 'Poin kamu belum cukup untuk menukar voucher ini.',
      }, 409);
    await _pumpReward(tester, backend);
    backend.summary = _summary(balance: 150);

    await tester.tap(find.text('Tukar').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-redeem')));
    await tester.pumpAndSettle();

    expect(
      find.text('Poin kamu belum cukup untuk menukar voucher ini.'),
      findsOneWidget,
    );
    expect(find.text('Voucher Berhasil Ditukar!'), findsNothing);
    expect(backend.summaryCalls, 2);
    expect(find.text('150'), findsOneWidget);
  });

  testWidgets('batal di langkah konfirmasi tidak memanggil server', (
    tester,
  ) async {
    final backend = _FakeRewardBackend()..onRedeem = (_) => _json({}, 500);
    await _pumpReward(tester, backend);

    await tester.tap(find.text('Tukar').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    expect(backend.redeemCalls, isEmpty);
    expect(find.text('2.430'), findsOneWidget);
  });

  testWidgets('tukar optimistic: saldo langsung turun lalu dikembalikan '
      'bila server gagal', (tester) async {
    final backend = _FakeRewardBackend()
      ..redeemGate = Completer<void>()
      ..onRedeem = (_) => _json({'detail': 'Server sedang gangguan.'}, 500);
    await _pumpReward(tester, backend);

    await tester.tap(find.text('Tukar').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-redeem')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    // Sebelum server menjawab: saldo sudah berkurang, voucher "Memproses...".
    expect(find.text('2.230'), findsOneWidget);
    expect(find.text('Memproses...'), findsOneWidget);
    expect(find.byKey(const Key('owned-voucher-pending')), findsOneWidget);

    backend.redeemGate!.complete();
    await tester.pumpAndSettle();

    expect(find.text('2.430'), findsOneWidget);
    expect(find.text('Memproses...'), findsNothing);
    expect(find.text('Server sedang gangguan.'), findsOneWidget);
  });

  testWidgets('gagal memuat menampilkan pesan dan tombol coba lagi', (
    tester,
  ) async {
    final backend = _FakeRewardBackend()..failSummary = true;
    await _pumpReward(tester, backend);

    expect(find.text('Data reward belum bisa dimuat'), findsOneWidget);
    expect(find.text('Server sedang sibuk.'), findsOneWidget);

    backend.failSummary = false;
    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();

    expect(find.text('2.430'), findsOneWidget);
  });

  testWidgets('menampilkan keterangan saat belum ada voucher dan riwayat', (
    tester,
  ) async {
    final backend = _FakeRewardBackend()
      ..summary = _summary(balance: 0, owned: [], transactions: []);
    await _pumpReward(tester, backend);

    expect(find.textContaining('Belum ada voucher.'), findsOneWidget);
    await _scrollTo(tester, find.textContaining('Belum ada riwayat poin.'));
    expect(find.textContaining('Belum ada riwayat poin.'), findsOneWidget);
    expect(find.text('Lihat semua'), findsNothing);
  });

  testWidgets('offline menampilkan data tersimpan dan banner mode offline', (
    tester,
  ) async {
    final cache = MemoryRewardCache();
    await cache.write(
      'reward_summary_guest',
      _summary(balance: 777),
      DateTime(2026, 11, 30, 19, 5),
    );
    final backend = _FakeRewardBackend()..failSummary = true;
    backend.failWithNetwork = true;
    await _pumpReward(tester, backend, cache: cache);

    expect(find.text('777'), findsOneWidget);
    expect(find.byKey(const Key('reward-offline-banner')), findsOneWidget);
    expect(
      find.textContaining('Mode offline · Data terakhir: 30 Nov 2026, 19.05'),
      findsOneWidget,
    );

    await tester.tap(find.text('Tukar').first);
    await tester.pumpAndSettle();
    expect(backend.redeemCalls, isEmpty);
  });

  testWidgets('riwayat memuat halaman berikutnya saat digulir ke bawah', (
    tester,
  ) async {
    final backend = _FakeRewardBackend()
      ..summary = {
        ..._summary(),
        'transactions_count': 4,
        'transactions_next_page': 2,
      }
      ..historyResponses = {
        '2': {
          'count': 4,
          'page': 2,
          'next_page': null,
          'results': [
            {
              'id': 0,
              'kind': 'pickup',
              'points_delta': 60,
              'balance_after': 60,
              'weight_kg': '12.0',
              'description': 'Setoran PK-0900 · 12,0 kg',
              'created_at': '2026-08-01T09:00:00',
            },
          ],
        },
      };
    await _pumpReward(tester, backend);

    await _scrollTo(tester, find.text('Lihat semua'));
    await tester.tap(find.text('Lihat semua'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const Key('reward-scroll')),
      const Offset(0, -3000),
    );
    await tester.pumpAndSettle();

    expect(backend.historyPages, ['2']);
    await tester.drag(
      find.byKey(const Key('reward-scroll')),
      const Offset(0, -3000),
    );
    await tester.pumpAndSettle();
    expect(find.text('Setoran PK-0900 · 12,0 kg'), findsOneWidget);
    expect(
      find.text('Semua riwayat sudah ditampilkan (4 entri)'),
      findsOneWidget,
    );
  });

  testWidgets('cari voucher memakai debounce 300 ms', (tester) async {
    final backend = _FakeRewardBackend();
    await _pumpReward(tester, backend);

    await tester.enterText(find.byKey(const Key('reward-search')), 'ongkir');
    await tester.pump(const Duration(milliseconds: 100));
    // Belum 300 ms: katalog belum disaring.
    expect(find.text('Rp 10.000'), findsWidgets);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('s.d. Rp 15.000'), findsOneWidget);
    expect(find.text('Diskon Grosir B2B'), findsNothing);

    await tester.tap(find.byTooltip('Hapus pencarian'));
    await tester.pumpAndSettle();
    expect(find.text('Diskon Grosir B2B'), findsOneWidget);
  });

  testWidgets('chip jenis menyaring katalog voucher', (tester) async {
    final backend = _FakeRewardBackend();
    await _pumpReward(tester, backend);

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('voucher-kind-chips')),
        matching: find.text('Grosir'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Diskon Grosir B2B'), findsOneWidget);
    expect(find.text('s.d. Rp 15.000'), findsNothing);
  });

  testWidgets('chip riwayat Penukaran meminta riwayat terfilter ke server', (
    tester,
  ) async {
    final backend = _FakeRewardBackend()
      ..historyResponses = {
        '1': {
          'count': 1,
          'page': 1,
          'next_page': null,
          'results': [
            {
              'id': 2,
              'kind': 'redemption',
              'points_delta': -200,
              'balance_after': 2254,
              'description': 'Tukar voucher Rp 10.000',
              'created_at': '2026-09-25T10:00:00',
            },
          ],
        },
      };
    await _pumpReward(tester, backend);
    final chips = find.byKey(const Key('history-kind-chips'));
    await _scrollTo(tester, chips);

    await tester.tap(
      find.descendant(of: chips, matching: find.text('Penukaran')),
    );
    await tester.pumpAndSettle();

    expect(backend.historyPages, ['1']);
    expect(find.text('Tukar voucher Rp 10.000'), findsOneWidget);
    expect(find.text('Setoran PK-0931 · 35,2 kg'), findsNothing);
  });

  test('validasi format kode voucher', () {
    expect(validateVoucherCode(''), 'Masukkan kode voucher.');
    expect(validateVoucherCode('DISKON10'), 'Kode voucher diawali "GLV-".');
    expect(
      validateVoucherCode('GLV-12'),
      'Setelah "GLV-" isi 8–12 huruf atau angka.',
    );
    expect(validateVoucherCode('glv-ab12cd34'), isNull);
    expect(validateVoucherCode('GLV-AB12CD34EF56'), isNull);
  });

  testWidgets('form cek kode: validasi langsung lalu status dari server', (
    tester,
  ) async {
    final backend = _FakeRewardBackend()
      ..checkResponses = {
        'GLV-8FQ2ABCD': (
          200,
          {
            'status': 'active',
            'detail': 'Voucher aktif dan bisa dipakai saat checkout.',
            'voucher': {
              'id': 7,
              'code': 'GLV-8FQ2ABCD',
              'title': 'Diskon Rp10.000',
              'value_label': 'Rp 10.000',
              'kind': 'discount',
              'expires_at': '2026-12-25T10:00:00',
              'available': true,
            },
          },
        ),
      };
    await _pumpReward(tester, backend);
    await _scrollTo(tester, find.byKey(const Key('open-voucher-check')));
    await tester.tap(find.byKey(const Key('open-voucher-check')));
    await tester.pumpAndSettle();

    final field = find.byKey(const Key('voucher-code-field'));
    final submit = find.byKey(const Key('voucher-check-submit'));
    GreenLoopButtonFinder.expectEnabled(tester, submit, isFalse);

    await tester.enterText(field, 'diskon');
    await tester.pump();
    expect(find.text('Kode voucher diawali "GLV-".'), findsOneWidget);
    GreenLoopButtonFinder.expectEnabled(tester, submit, isFalse);

    // Huruf kecil otomatis jadi huruf besar.
    await tester.enterText(field, 'glv-8fq2abcd');
    await tester.pump();
    expect(find.text('GLV-8FQ2ABCD'), findsWidgets);
    expect(find.text('Kode voucher diawali "GLV-".'), findsNothing);
    GreenLoopButtonFinder.expectEnabled(tester, submit, isTrue);

    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(backend.checkedCodes, ['GLV-8FQ2ABCD']);
    expect(find.byKey(const Key('voucher-check-result')), findsOneWidget);
    expect(
      find.textContaining('Voucher aktif dan bisa dipakai saat checkout.'),
      findsOneWidget,
    );
  });

  testWidgets('form cek kode mengecek otomatis setelah berhenti mengetik', (
    tester,
  ) async {
    final backend = _FakeRewardBackend()
      ..checkResponses = {
        'GLV-8FQ2ABCD': (
          200,
          {
            'status': 'active',
            'detail': 'Voucher aktif dan bisa dipakai saat checkout.',
            'voucher': {
              'id': 3,
              'code': 'GLV-8FQ2ABCD',
              'title': 'Diskon Rp10.000',
              'available': true,
            },
          },
        ),
      };
    await _pumpReward(tester, backend);
    await _scrollTo(tester, find.byKey(const Key('open-voucher-check')));
    await tester.tap(find.byKey(const Key('open-voucher-check')));
    await tester.pumpAndSettle();
    final field = find.byKey(const Key('voucher-code-field'));

    // Format belum valid: tidak ada permintaan ke server.
    await tester.enterText(field, 'GLV-8FQ2');
    await tester.pump(const Duration(seconds: 1));
    expect(backend.checkedCodes, isEmpty);

    // Masih mengetik (belum lewat jeda): belum dicek.
    await tester.enterText(field, 'GLV-8FQ2ABC');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(field, 'GLV-8FQ2ABCD');
    await tester.pump(const Duration(milliseconds: 300));
    expect(backend.checkedCodes, isEmpty);

    // Berhenti mengetik: dicek sekali, otomatis.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(backend.checkedCodes, ['GLV-8FQ2ABCD']);
    expect(find.byKey(const Key('voucher-check-result')), findsOneWidget);

    // Kode yang sama tidak dicek ulang otomatis.
    await tester.pump(const Duration(seconds: 1));
    expect(backend.checkedCodes, ['GLV-8FQ2ABCD']);
  });

  testWidgets('form cek kode menampilkan penolakan server di bawah kolom', (
    tester,
  ) async {
    final backend = _FakeRewardBackend();
    await _pumpReward(tester, backend);
    await _scrollTo(tester, find.byKey(const Key('open-voucher-check')));
    await tester.tap(find.byKey(const Key('open-voucher-check')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('voucher-code-field')),
      'GLV-TIDAKADA01',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('voucher-check-submit')));
    await tester.pumpAndSettle();

    expect(
      find.text('Kode voucher tidak ditemukan di akun kamu.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('voucher-check-result')), findsNothing);
  });

  testWidgets('tahan lama kartu voucher menyalin kode dengan getar ringan', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final backend = _FakeRewardBackend();
    await _pumpReward(tester, backend);
    final card = find.byKey(const ValueKey('owned-voucher-7'));
    await _scrollTo(tester, card);

    await tester.longPress(card);
    await tester.pump();

    final copy = calls.singleWhere((c) => c.method == 'Clipboard.setData');
    expect((copy.arguments as Map)['text'], 'GLV-8FQ2ABCD');
    expect(calls.any((c) => c.method == 'HapticFeedback.vibrate'), isTrue);
    expect(find.textContaining('Kode GLV-8FQ2ABCD disalin'), findsOneWidget);
  });

  testWidgets('geser kartu voucher ke kiri membuka detail voucher', (
    tester,
  ) async {
    final backend = _FakeRewardBackend();
    await _pumpReward(tester, backend);
    final card = find.byKey(const ValueKey('owned-voucher-7'));
    await _scrollTo(tester, card);

    await tester.fling(card, const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('voucher-detail-sheet')), findsOneWidget);
    expect(find.text('Salin Kode'), findsOneWidget);
    expect(find.text('25 Des 2026'), findsOneWidget);
  });

  testWidgets('tap kartu voucher membalik kartu ke sisi kode besar', (
    tester,
  ) async {
    final backend = _FakeRewardBackend();
    await _pumpReward(tester, backend);
    final card = find.byKey(const ValueKey('owned-voucher-7'));
    final back = find.byKey(const ValueKey('owned-voucher-back-7'));
    await _scrollTo(tester, card);
    final height = tester.getSize(card).height;

    await tester.tap(card);
    await tester.pump(OwnedVoucherCard.flipDuration ~/ 4);
    expect(back, findsNothing, reason: 'masih setengah jalan memutar');
    await tester.pumpAndSettle();

    expect(back, findsOneWidget);
    expect(tester.getSize(card).height, height, reason: 'tinggi tetap');
    expect(find.byKey(const Key('voucher-detail-sheet')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('owned-voucher-detail-7')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('voucher-detail-sheet')), findsOneWidget);

    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(back, findsNothing);
  });

  testWidgets('sisi belakang kartu punya tombol salin kode', (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final backend = _FakeRewardBackend();
    await _pumpReward(tester, backend);
    final card = find.byKey(const ValueKey('owned-voucher-7'));
    await _scrollTo(tester, card);
    await tester.tap(card);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('owned-voucher-copy-7')));
    await tester.pump();

    final copy = calls.singleWhere((c) => c.method == 'Clipboard.setData');
    expect((copy.arguments as Map)['text'], 'GLV-8FQ2ABCD');
  });

  testWidgets('animasi dikurangi: kartu langsung terbalik tanpa transisi', (
    tester,
  ) async {
    final backend = _FakeRewardBackend();
    await _pumpReward(tester, backend);
    final card = find.byKey(const ValueKey('owned-voucher-7'));
    await _scrollTo(tester, card);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pump();

    await tester.tap(card);
    // Satu frame tanpa jeda waktu: dengan animasi normal kartu belum terbalik.
    await tester.pump();

    expect(find.byKey(const ValueKey('owned-voucher-back-7')), findsOneWidget);
  });

  group('tata letak responsif', () {
    for (final (name, size, wide) in [
      ('HP kecil 360x800', const Size(360, 800), false),
      ('HP 390x844', const Size(390, 844), false),
      ('HP landscape 844x390', const Size(844, 390), true),
      ('tablet portrait 800x1280', const Size(800, 1280), true),
      ('tablet landscape 1280x800', const Size(1280, 800), true),
    ]) {
      testWidgets('$name tanpa overflow', (tester) async {
        await _pumpReward(tester, _FakeRewardBackend(), size: size);

        expect(tester.takeException(), isNull);
        expect(find.text('2.430'), findsOneWidget);
        expect(
          find.byKey(const Key('reward-wide-layout')),
          wide ? findsOneWidget : findsNothing,
        );
        expect(
          find.byKey(const Key('voucher-grid')),
          wide ? findsOneWidget : findsNothing,
        );
        expect(
          find.byKey(const Key('voucher-catalog')),
          wide ? findsNothing : findsOneWidget,
        );
      });
    }

    testWidgets('tablet: riwayat tampil di kolom kanan tanpa menggulir', (
      tester,
    ) async {
      await _pumpReward(
        tester,
        _FakeRewardBackend(),
        size: const Size(800, 1280),
      );

      final history = tester.getTopLeft(find.text('Riwayat Poin'));
      final points = tester.getTopLeft(find.text('Saldo tersedia'));
      expect(history.dx, greaterThan(points.dx + 300));
      expect(find.text('Setoran PK-0931 · 35,2 kg').hitTestable(), findsOne);
    });

    testWidgets('tablet: detail voucher tampil di panel samping', (
      tester,
    ) async {
      await _pumpReward(
        tester,
        _FakeRewardBackend(),
        size: const Size(1280, 800),
      );
      final card = find.byKey(const ValueKey('owned-voucher-7'));
      await _scrollTo(tester, card);

      await tester.fling(card, const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();

      final panel = find.byKey(const Key('voucher-detail-panel'));
      expect(panel, findsOneWidget);
      expect(find.byKey(const Key('voucher-detail-sheet')), findsNothing);
      expect(panel.hitTestable(), findsOneWidget, reason: 'panel tergulir');
      expect(
        tester.getTopLeft(panel).dx,
        greaterThan(tester.getTopLeft(card).dx + 300),
      );
      expect(
        find.descendant(of: panel, matching: find.text('25 Des 2026')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.tap(
        find.descendant(of: panel, matching: find.text('Tutup')),
      );
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
    });

    testWidgets('font sistem besar (1.3x) di HP kecil tanpa overflow', (
      tester,
    ) async {
      await _pumpReward(
        tester,
        _FakeRewardBackend(),
        size: const Size(360, 800),
        textScale: 1.3,
      );
      await _scrollTo(tester, find.text('Riwayat Poin'));

      expect(tester.takeException(), isNull);
    });

    testWidgets('form cek kode tidak tertutup keyboard', (tester) async {
      await _pumpReward(
        tester,
        _FakeRewardBackend(),
        size: const Size(360, 800),
      );
      await _scrollTo(tester, find.byKey(const Key('open-voucher-check')));
      await tester.tap(find.byKey(const Key('open-voucher-check')));
      await tester.pumpAndSettle();

      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final submit = find.byKey(const Key('voucher-check-submit'));
      expect(submit.hitTestable(), findsOneWidget);
      expect(tester.getBottomLeft(submit).dy, lessThanOrEqualTo(800 - 320));
    });
  });

  testWidgets('skeleton tampil selama data pertama dimuat lalu berganti', (
    tester,
  ) async {
    final backend = _FakeRewardBackend()..summaryGate = Completer<void>();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: GreenLoopTheme.light,
        home: Scaffold(
          body: WasteRewardPage(
            service: backend.service,
            cache: MemoryRewardCache(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const Key('reward-loading')), findsOneWidget);
    expect(find.text('2.430'), findsNothing);

    backend.summaryGate!.complete();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('reward-loading')), findsNothing);
    expect(find.text('2.430'), findsOneWidget);
    expect(find.text('72%'), findsOneWidget);
  });

  testWidgets('tab Reward Mitra membuka halaman Waste & Reward', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        theme: GreenLoopTheme.light,
        home: const RoleNavigationPage(role: UserRole.mitra),
      ),
    );

    await tester.tap(find.text('Reward'));
    await tester.pumpAndSettle();

    expect(find.byType(WasteRewardPage), findsOneWidget);
  });
}

/// Cek apakah [GreenLoopButton] di [finder] bisa ditekan.
abstract final class GreenLoopButtonFinder {
  static void expectEnabled(
    WidgetTester tester,
    Finder finder,
    Matcher matcher,
  ) {
    final button = tester.widget<GreenLoopButton>(finder);
    expect(button.onPressed != null, matcher);
  }
}
