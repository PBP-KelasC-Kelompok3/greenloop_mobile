import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/core/network/session_cookie_store.dart';
import 'package:greenloop_mobile/features/waste_reward/data/reward_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

RewardService _service(Future<http.Response> Function(http.Request) handler) {
  final client = MockClient((request) async {
    if (request.url.path == '/api/auth/csrf/') {
      return _json({'csrf_token': 'csrf-test'});
    }
    return handler(request);
  });
  return RewardService(
    ApiClient(
      baseUrl: 'http://localhost:8000',
      client: client,
      cookieStore: MemorySessionCookieStore(),
    ),
  );
}

const _summaryJson = {
  'balance': 2430,
  'points_per_kg': 5,
  'membership_tier': 'Silver',
  'membership': {
    'tier': 'Silver',
    'next_tier': 'Gold',
    'next_threshold': 3000,
    'points_to_next': 570,
    'progress': 72,
    'is_max_level': false,
  },
  'vouchers': [
    {
      'id': 1,
      'code': 'diskon-10k',
      'title': 'Diskon Rp10.000',
      'kind': 'discount',
      'value_label': 'Rp 10.000',
      'points_cost': 200,
      'description': 'Min. belanja Rp50.000',
      'valid_days': 30,
      'can_redeem': true,
    },
    {
      'id': 4,
      'code': 'grosir-b2b',
      'title': 'Diskon Grosir B2B 15%',
      'kind': 'wholesale',
      'value_label': '15%',
      'points_cost': 5000,
      'description': '',
      'valid_days': 30,
      'can_redeem': false,
    },
  ],
  'owned_vouchers': [
    {
      'id': 9,
      'code': 'GLV-8FQ2ABCD',
      'title': 'Diskon Rp10.000',
      'value_label': 'Rp 10.000',
      'kind': 'discount',
      'points_spent': 200,
      'acquired_at': '2026-11-25T10:00:00+07:00',
      'expires_at': '2026-12-25T10:00:00+07:00',
      'used_at': null,
      'available': true,
    },
  ],
  'transactions': [
    {
      'id': 3,
      'kind': 'pickup',
      'points_delta': 176,
      'balance_after': 2430,
      'weight_kg': '35.2',
      'description': 'Setoran PK-0931 · 35,2 kg',
      'created_at': '2026-11-26T09:00:00+07:00',
    },
    {
      'id': 2,
      'kind': 'redemption',
      'points_delta': -200,
      'balance_after': 2254,
      'weight_kg': null,
      'description': 'Tukar voucher Rp 10.000',
      'created_at': '2026-11-25T10:00:00+07:00',
    },
  ],
};

void main() {
  group('RewardMembership.fromBalance', () {
    test('mengikuti ambang level backend', () {
      for (final (balance, tier, next, toNext, progress) in [
        (0, 'Bronze', 'Silver', 1000, 0),
        (500, 'Bronze', 'Silver', 500, 50),
        (1000, 'Silver', 'Gold', 2000, 0),
        (2430, 'Silver', 'Gold', 570, 72),
        (4000, 'Gold', 'Platinum', 1000, 50),
      ]) {
        final m = RewardMembership.fromBalance(balance);
        expect(m.tier, tier, reason: '$balance');
        expect(m.nextTier, next, reason: '$balance');
        expect(m.pointsToNext, toNext, reason: '$balance');
        expect(m.progress, progress, reason: '$balance');
        expect(m.isMaxLevel, isFalse, reason: '$balance');
      }
    });

    test('Platinum adalah level maksimal', () {
      final m = RewardMembership.fromBalance(9000);
      expect(m.tier, 'Platinum');
      expect(m.pointsToNext, 0);
      expect(m.progress, 100);
      expect(m.isMaxLevel, isTrue);
    });
  });

  group('RewardService.summary', () {
    test('mengurai saldo, level, voucher, dan riwayat', () async {
      late Uri requested;
      final service = _service((request) async {
        requested = request.url;
        return _json(_summaryJson);
      });

      final summary = await service.summary();

      expect(requested.path, '/api/rewards/');
      expect(summary.balance, 2430);
      expect(summary.pointsPerKg, 5);
      expect(summary.membership.tier, 'Silver');
      expect(summary.membership.nextTier, 'Gold');
      expect(summary.membership.pointsToNext, 570);
      expect(summary.membership.progress, 72);

      expect(summary.vouchers, hasLength(2));
      expect(summary.vouchers.first.canRedeem, isTrue);
      expect(summary.vouchers.last.isWholesale, isTrue);
      expect(summary.vouchers.last.kindLabel, 'Diskon Grosir B2B');

      final owned = summary.ownedVouchers.single;
      expect(owned.code, 'GLV-8FQ2ABCD');
      expect(owned.available, isTrue);
      expect(owned.isUsed, isFalse);
      expect(owned.expiresAt, isNotNull);

      expect(summary.transactions.first.weightKg, 35.2);
      expect(summary.transactions.first.isCredit, isTrue);
      expect(summary.transactions.first.description, contains('·'));
      expect(summary.transactions.last.weightKg, isNull);
      expect(summary.transactions.last.isCredit, isFalse);
    });

    test(
      'menghitung level sendiri bila server belum mengirim membership',
      () async {
        final json = Map<String, dynamic>.of(_summaryJson)
          ..remove('membership');
        final service = _service((_) async => _json(json));

        final summary = await service.summary();

        expect(summary.membership.tier, 'Silver');
        expect(summary.membership.pointsToNext, 570);
        expect(summary.membership.progress, 72);
      },
    );

    test('minimum_subtotal voucher ikut terbaca', () async {
      final json = Map<String, dynamic>.of(_summaryJson)
        ..['vouchers'] = [
          {
            'id': 9,
            'title': 'Promo',
            'kind': 'discount',
            'minimum_subtotal': 50000,
          },
        ]
        ..['owned_vouchers'] = [
          {'id': 3, 'code': 'GLV-MIN00001', 'minimum_subtotal': 75000},
        ];
      final service = _service((_) async => _json(json));

      final summary = await service.summary();

      expect(summary.vouchers.single.minimumSubtotal, 50000);
      expect(summary.ownedVouchers.single.minimumSubtotal, 75000);
    });

    test('level dihitung dari lifetime_points, bukan saldo', () async {
      // Saldo tinggal 400 karena sudah tukar voucher, tetapi total poin yang
      // pernah didapat 1.200: level tetap Silver.
      final json = Map<String, dynamic>.of(_summaryJson)
        ..remove('membership')
        ..['balance'] = 400
        ..['lifetime_points'] = 1200;
      final service = _service((_) async => _json(json));

      final summary = await service.summary();

      expect(summary.balance, 400);
      expect(summary.lifetimePoints, 1200);
      expect(summary.membership.tier, 'Silver');
      expect(summary.membership.pointsToNext, 1800);
    });

    test(
      'melempar ApiException dengan pesan server untuk akun non-Mitra',
      () async {
        final service = _service(
          (_) async => _json({
            'detail': 'Fitur ini hanya tersedia untuk akun Mitra.',
          }, 403),
        );

        expect(
          service.summary(),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 403)
                .having((e) => e.message, 'message', contains('Mitra')),
          ),
        );
      },
    );
  });

  group('RewardService.transactions', () {
    test(
      'meminta halaman dan filter jenis, mengurai halaman berikutnya',
      () async {
        late Uri requested;
        final service = _service((request) async {
          requested = request.url;
          return _json({
            'count': 25,
            'page': 2,
            'next_page': null,
            'results': [
              {
                'id': 4,
                'kind': 'redemption',
                'points_delta': -200,
                'balance_after': 100,
                'description': 'Tukar voucher Rp 10.000',
              },
            ],
          });
        });

        final page = await service.transactions(page: 2, kind: 'redemption');

        expect(requested.path, '/api/rewards/transactions/');
        expect(requested.queryParameters, {'page': '2', 'kind': 'redemption'});
        expect(page.count, 25);
        expect(page.nextPage, isNull);
        expect(page.results.single.pointsDelta, -200);
      },
    );

    test('ringkasan membawa jumlah dan halaman riwayat berikutnya', () async {
      final service = _service(
        (_) async => _json({
          ..._summaryJson,
          'transactions_count': 45,
          'transactions_next_page': 2,
        }),
      );

      final summary = await service.summary();

      expect(summary.transactionsCount, 45);
      expect(summary.transactionsNextPage, 2);
    });
  });

  group('RewardService.checkVoucher', () {
    test('mengirim kode dan mengurai status voucher', () async {
      late Uri requested;
      final service = _service((request) async {
        requested = request.url;
        return _json({
          'status': 'active',
          'detail': 'Voucher aktif dan bisa dipakai saat checkout.',
          'voucher': {
            'id': 9,
            'code': 'GLV-8FQ2ABCD',
            'title': 'Diskon Rp10.000',
            'value_label': 'Rp 10.000',
            'kind': 'discount',
            'available': true,
          },
        });
      });

      final result = await service.checkVoucher('GLV-8FQ2ABCD');

      expect(requested.path, '/api/rewards/vouchers/check/');
      expect(requested.queryParameters['code'], 'GLV-8FQ2ABCD');
      expect(result.isActive, isTrue);
      expect(result.voucher.code, 'GLV-8FQ2ABCD');
    });

    test('kode tak dikenal dilempar sebagai ApiException 404', () async {
      final service = _service(
        (_) async => _json({
          'detail': 'Kode voucher tidak ditemukan di akun kamu.',
        }, 404),
      );

      expect(
        service.checkVoucher('GLV-NOTFOUND01'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 404)),
      );
    });
  });

  group('RewardService.redeem', () {
    test('POST dengan CSRF dan mengurai voucher baru', () async {
      late http.Request sent;
      final service = _service((request) async {
        sent = request;
        return _json({
          'detail': 'Voucher berhasil ditukar.',
          'balance': 2230,
          'membership': {
            'tier': 'Silver',
            'next_tier': 'Gold',
            'next_threshold': 3000,
            'points_to_next': 770,
            'progress': 62,
            'is_max_level': false,
          },
          'voucher': {
            'id': 10,
            'code': 'GLV-NEWCODE1',
            'title': 'Diskon Rp10.000',
            'value_label': 'Rp 10.000',
            'kind': 'discount',
            'points_spent': 200,
            'acquired_at': '2026-11-30T10:00:00+07:00',
            'expires_at': '2026-12-30T10:00:00+07:00',
            'used_at': null,
            'available': true,
          },
          'transaction': {
            'id': 11,
            'kind': 'redemption',
            'points_delta': -200,
            'balance_after': 2230,
            'weight_kg': null,
            'description': 'Tukar voucher Rp 10.000',
            'created_at': '2026-11-30T10:00:00+07:00',
          },
        }, 201);
      });

      final result = await service.redeem(1);

      expect(sent.method, 'POST');
      expect(sent.url.path, '/api/rewards/redeem/1/');
      expect(sent.headers['X-CSRFToken'], 'csrf-test');
      expect(result.balance, 2230);
      expect(result.membership.pointsToNext, 770);
      expect(result.voucher.code, 'GLV-NEWCODE1');
      expect(result.transaction?.pointsDelta, -200);
    });

    test(
      'tetap jalan bila server belum mengirim membership dan transaksi',
      () async {
        final service = _service(
          (_) async => _json({
            'balance': 900,
            'voucher': {'id': 1, 'code': 'GLV-OLDAPI01', 'available': true},
          }, 201),
        );

        final result = await service.redeem(1);

        expect(result.membership.tier, 'Bronze');
        expect(result.membership.pointsToNext, 100);
        expect(result.transaction, isNull);
        expect(result.voucher.code, 'GLV-OLDAPI01');
      },
    );

    test(
      'poin kurang menghasilkan ApiException 409 dengan pesan server',
      () async {
        final service = _service(
          (_) async => _json({
            'detail': 'Poin kamu belum cukup untuk menukar voucher ini.',
          }, 409),
        );

        expect(
          service.redeem(4),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 409)
                .having((e) => e.message, 'message', contains('belum cukup')),
          ),
        );
      },
    );
  });
}
