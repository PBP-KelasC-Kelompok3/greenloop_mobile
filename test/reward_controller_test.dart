import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/core/network/session_cookie_store.dart';
import 'package:greenloop_mobile/features/waste_reward/data/reward_cache.dart';
import 'package:greenloop_mobile/features/waste_reward/data/reward_service.dart';
import 'package:greenloop_mobile/features/waste_reward/state/reward_controller.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _tx(int id, {String kind = 'pickup'}) => {
  'id': id,
  'kind': kind,
  'points_delta': kind == 'pickup' ? 10 : -10,
  'balance_after': 1000,
  'description': 'Entri $id',
};

Map<String, dynamic> _summary({
  int balance = 1000,
  List<Map<String, dynamic>> transactions = const [],
  int? nextPage,
  bool withExtraVouchers = false,
}) => {
  'balance': balance,
  'transactions_count': transactions.length + (nextPage == null ? 0 : 20),
  'transactions_next_page': nextPage,
  'points_per_kg': 5,
  'vouchers': [
    {
      'id': 1,
      'code': 'diskon-10k',
      'title': 'Diskon Rp10.000',
      'kind': 'discount',
      'value_label': 'Rp 10.000',
      'points_cost': 200,
      'can_redeem': balance >= 200,
    },
    if (withExtraVouchers) ...[
      {
        'id': 2,
        'code': 'ongkir-15k',
        'title': 'Gratis Ongkir s.d. Rp15.000',
        'kind': 'shipping',
        'value_label': 's.d. Rp 15.000',
        'points_cost': 300,
      },
      {
        'id': 3,
        'code': 'grosir-b2b',
        'title': 'Diskon Grosir B2B 15%',
        'kind': 'wholesale',
        'value_label': '15%',
        'points_cost': 3000,
      },
    ],
  ],
  'owned_vouchers': <Object>[],
  'transactions': transactions,
};

Map<String, dynamic> _redeemed(int balance) => {
  'balance': balance,
  'voucher': {
    'id': 5,
    'code': 'GLV-AAAA1111BBBB',
    'title': 'Diskon Rp10.000',
    'value_label': 'Rp 10.000',
    'kind': 'discount',
    'points_spent': 200,
    'available': true,
  },
  'transaction': {
    'id': 9,
    'kind': 'redemption',
    'points_delta': -200,
    'balance_after': balance,
    'description': 'Tukar voucher Rp 10.000',
  },
};

/// Server tiruan yang respons tiap endpoint-nya bisa diatur per test.
class _Server {
  Future<http.Response> Function() onSummary = () async => _json(_summary());
  Future<http.Response> Function() onRedeem = () async => _json(_redeemed(800));
  Future<http.Response> Function(Uri url) onHistory = (url) async =>
      http.Response('Not Found', 404);
  final historyRequests = <Uri>[];
  int summaryCalls = 0;
  int redeemCalls = 0;

  RewardService get service => RewardService(
    ApiClient(
      baseUrl: 'http://localhost:8000',
      cookieStore: MemorySessionCookieStore(),
      client: MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/auth/csrf/') return _json({'csrf_token': 'csrf'});
        if (path == '/api/rewards/') {
          summaryCalls++;
          return onSummary();
        }
        if (path == '/api/rewards/transactions/') {
          historyRequests.add(request.url);
          return onHistory(request.url);
        }
        if (path.startsWith('/api/rewards/redeem/')) {
          redeemCalls++;
          return onRedeem();
        }
        return http.Response('Not Found', 404);
      }),
    ),
  );
}

RewardVoucherOffer _offer(RewardController controller) =>
    controller.summary!.vouchers.first;

void main() {
  test('429 dari rate limit server diterjemahkan ke pesan Indonesia', () {
    expect(
      rewardErrorMessage(
        const ApiException(statusCode: 429, message: 'Request was throttled.'),
      ),
      'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.',
    );
    expect(
      rewardErrorMessage(
        const ApiException(statusCode: 409, message: 'Poin kurang.'),
      ),
      'Poin kurang.',
    );
  });

  group('load', () {
    test('initial → loading → success', () async {
      final server = _Server();
      final controller = RewardController(server.service);
      final seen = <RewardStatus>[];
      controller.addListener(() => seen.add(controller.status));

      expect(controller.status, RewardStatus.initial);
      final error = await controller.load();

      expect(error, isNull);
      expect(seen, [RewardStatus.loading, RewardStatus.success]);
      expect(controller.summary!.balance, 1000);
    });

    test('gagal pertama kali → error dengan pesan server', () async {
      final server = _Server()
        ..onSummary = () async => _json({'detail': 'Server sibuk.'}, 503);
      final controller = RewardController(server.service);

      final error = await controller.load();

      expect(error, 'Server sibuk.');
      expect(controller.status, RewardStatus.error);
      expect(controller.summary, isNull);
    });

    test('muat ulang memakai status refreshing dan menyimpan data lama '
        'bila gagal', () async {
      final server = _Server();
      final controller = RewardController(server.service);
      await controller.load();
      server.onSummary = () async => throw http.ClientException('offline');
      final seen = <RewardStatus>[];
      controller.addListener(() => seen.add(controller.status));

      final error = await controller.load();

      expect(seen, [RewardStatus.refreshing, RewardStatus.success]);
      expect(error, contains('Tidak dapat terhubung'));
      expect(controller.summary!.balance, 1000);
    });
  });

  group('redeem', () {
    test('berhasil: saldo, voucher, dan riwayat diperbarui', () async {
      final server = _Server();
      final controller = RewardController(server.service);
      await controller.load();

      final outcome = await controller.redeem(_offer(controller));

      expect(outcome, isA<RedeemSuccess>());
      expect(controller.summary!.balance, 800);
      expect(controller.summary!.ownedVouchers.first.code, 'GLV-AAAA1111BBBB');
      expect(controller.summary!.transactions.first.pointsDelta, -200);
      expect(controller.isRedeeming, isFalse);
    });

    test('optimistic: saldo dan voucher sementara tampil sebelum server '
        'menjawab, lalu diganti data server', () async {
      final server = _Server();
      final gate = Completer<http.Response>();
      server.onRedeem = () => gate.future;
      final controller = RewardController(server.service);
      await controller.load();

      final tierBefore = controller.summary!.membership.tier;
      final pending = controller.redeem(_offer(controller));
      await Future<void>.delayed(Duration.zero);
      expect(controller.summary!.balance, 800);
      expect(controller.summary!.ownedVouchers.first.pending, isTrue);
      // Level dari total poin kumulatif: saldo turun, level tidak ikut turun.
      expect(controller.summary!.membership.tier, tierBefore);

      gate.complete(_json(_redeemed(800)));
      await pending;
      final first = controller.summary!.ownedVouchers.first;
      expect(first.pending, isFalse);
      expect(first.code, 'GLV-AAAA1111BBBB');
      expect(controller.summary!.membership.tier, tierBefore);
    });

    test(
      'level mengikuti server setelah tukar bila lifetime_points dikirim',
      () async {
        final server = _Server()
          ..onRedeem = () async => _json({
            ..._redeemed(800),
            'lifetime_points': 1000,
            'membership': {
              'tier': 'Silver',
              'next_tier': 'Gold',
              'next_threshold': 3000,
              'points_to_next': 2000,
              'progress': 0,
              'is_max_level': false,
            },
          });
        final controller = RewardController(server.service);
        await controller.load();

        await controller.redeem(_offer(controller));

        expect(controller.summary!.balance, 800);
        expect(controller.summary!.lifetimePoints, 1000);
        expect(controller.summary!.membership.tier, 'Silver');
        expect(controller.summary!.membership.pointsToNext, 2000);
      },
    );

    test('rollback ke keadaan sebelum menukar bila gagal', () async {
      final server = _Server()
        ..onRedeem = () async => throw http.ClientException('putus');
      final controller = RewardController(server.service);
      await controller.load();
      final before = controller.summary;

      final outcome = await controller.redeem(_offer(controller));

      expect(outcome, isA<RedeemFailure>());
      expect(controller.summary, same(before));
      expect(controller.summary!.balance, 1000);
      expect(controller.summary!.ownedVouchers, isEmpty);
    });

    test('tidak memanggil server bila poin kurang', () async {
      final server = _Server()
        ..onSummary = () async => _json(_summary(balance: 100));
      final controller = RewardController(server.service);
      await controller.load();

      final outcome = await controller.redeem(_offer(controller));

      expect(outcome, isA<RedeemSkipped>());
      expect(server.redeemCalls, 0);
    });

    test('mengabaikan tap kedua selama penukaran berjalan', () async {
      final server = _Server();
      final gate = Completer<http.Response>();
      server.onRedeem = () => gate.future;
      final controller = RewardController(server.service);
      await controller.load();
      final voucher = _offer(controller);

      final first = controller.redeem(voucher);
      await Future<void>.delayed(Duration.zero);
      final second = await controller.redeem(voucher);
      gate.complete(_json(_redeemed(800)));
      await first;

      expect(second, isA<RedeemSkipped>());
      expect(server.redeemCalls, 1);
    });

    test('409 mengembalikan pesan server dan memuat ulang data', () async {
      final server = _Server()
        ..onRedeem = () async =>
            _json({'detail': 'Poin kamu belum cukup.'}, 409);
      final controller = RewardController(server.service);
      await controller.load();

      final outcome = await controller.redeem(_offer(controller));
      await Future<void>.delayed(Duration.zero);

      expect((outcome as RedeemFailure).message, 'Poin kamu belum cukup.');
      expect(server.summaryCalls, 2);
    });
  });

  group('cache offline', () {
    final savedAt = DateTime(2026, 11, 30, 19, 5);

    test('menyimpan respons server dengan waktu simpan', () async {
      final cache = MemoryRewardCache();
      final controller = RewardController(
        _Server().service,
        cache: cache,
        cacheKey: 'reward_summary_7',
        clock: () => savedAt,
      );

      await controller.load();

      final cached = await cache.read('reward_summary_7');
      expect(cached!.json['balance'], 1000);
      expect(cached.savedAt, savedAt);
      expect(controller.cachedAt, isNull);
    });

    test('cache tampil dulu (refreshing) lalu diganti data server', () async {
      final cache = MemoryRewardCache();
      await cache.write('k', _summary(balance: 400), savedAt);
      final server = _Server();
      final gate = Completer<http.Response>();
      server.onSummary = () => gate.future;
      final controller = RewardController(
        server.service,
        cache: cache,
        cacheKey: 'k',
      );

      final loading = controller.load();
      await Future<void>.delayed(Duration.zero);
      expect(controller.status, RewardStatus.refreshing);
      expect(controller.summary!.balance, 400);
      expect(controller.cachedAt, savedAt);

      gate.complete(_json(_summary(balance: 1500)));
      await loading;
      expect(controller.summary!.balance, 1500);
      expect(controller.cachedAt, isNull);
      expect(controller.isOffline, isFalse);
    });

    test('offline: data cache tetap tampil dan tukar dinonaktifkan', () async {
      final cache = MemoryRewardCache();
      await cache.write('k', _summary(balance: 900), savedAt);
      final server = _Server()
        ..onSummary = () async => throw http.ClientException('offline');
      final controller = RewardController(
        server.service,
        cache: cache,
        cacheKey: 'k',
      );

      await controller.load();

      expect(controller.status, RewardStatus.success);
      expect(controller.isOffline, isTrue);
      expect(controller.cachedAt, savedAt);
      expect(controller.canRedeem(_offer(controller)), isFalse);
      expect(await controller.redeem(_offer(controller)), isA<RedeemSkipped>());
      expect(server.redeemCalls, 0);
    });

    test('penolakan server (bukan koneksi) tidak dianggap offline', () async {
      final cache = MemoryRewardCache();
      await cache.write('k', _summary(), savedAt);
      final server = _Server()
        ..onSummary = () async => _json({'detail': 'Sesi habis.'}, 403);
      final controller = RewardController(
        server.service,
        cache: cache,
        cacheKey: 'k',
      );

      expect(await controller.load(), 'Sesi habis.');
      expect(controller.isOffline, isFalse);
    });

    test('cache milik akun lain tidak dipakai', () async {
      final cache = MemoryRewardCache();
      await cache.write('reward_summary_1', _summary(balance: 4321), savedAt);
      final server = _Server()
        ..onSummary = () async => throw http.ClientException('offline');
      final controller = RewardController(
        server.service,
        cache: cache,
        cacheKey: 'reward_summary_2',
      );

      await controller.load();

      expect(controller.summary, isNull);
      expect(controller.status, RewardStatus.error);
    });
  });

  group('riwayat (infinite scroll)', () {
    test(
      'memuat halaman berikutnya, membuang entri ganda, berhenti di akhir',
      () async {
        final server = _Server()
          ..onSummary = (() async =>
              _json(_summary(transactions: [_tx(3), _tx(2)], nextPage: 2)))
          ..onHistory = (url) async => _json({
            'count': 3,
            'page': 2,
            'next_page': null,
            'results': [_tx(2), _tx(1)],
          });
        final controller = RewardController(server.service);
        await controller.load();
        expect(controller.history.map((e) => e.id), [3, 2]);
        expect(controller.hasMoreHistory, isTrue);

        await controller.loadMoreHistory();

        expect(server.historyRequests.single.queryParameters['page'], '2');
        expect(controller.history.map((e) => e.id), [3, 2, 1]);
        expect(controller.hasMoreHistory, isFalse);
        expect(controller.historyCount, 3);

        await controller.loadMoreHistory();
        expect(server.historyRequests, hasLength(1));
      },
    );

    test(
      'gagal memuat halaman berikutnya menyimpan pesan dan bisa diulang',
      () async {
        final server = _Server()
          ..onSummary = (() async =>
              _json(_summary(transactions: [_tx(3)], nextPage: 2)))
          ..onHistory = (url) async => throw http.ClientException('putus');
        final controller = RewardController(server.service);
        await controller.load();

        await controller.loadMoreHistory();
        expect(controller.historyError, contains('Tidak dapat terhubung'));
        expect(controller.isLoadingHistory, isFalse);
        expect(controller.hasMoreHistory, isTrue);

        server.onHistory = (url) async => _json({
          'count': 2,
          'page': 2,
          'next_page': null,
          'results': [_tx(1)],
        });
        await controller.loadMoreHistory();
        expect(controller.historyError, isNull);
        expect(controller.history.map((e) => e.id), [3, 1]);
      },
    );

    test('tukar voucher menambahkan entri penukaran di awal riwayat', () async {
      final server = _Server()
        ..onSummary = () async => _json(_summary(transactions: [_tx(3)]));
      final controller = RewardController(server.service);
      await controller.load();
      server.onSummary = () => Completer<http.Response>().future;

      await controller.redeem(_offer(controller));

      expect(controller.history.map((e) => e.id), [9, 3]);
    });
  });

  group('cari dan filter', () {
    Future<RewardController> loaded(_Server server) async {
      final controller = RewardController(server.service);
      await controller.load();
      return controller;
    }

    test(
      'filter jenis voucher dan kata kunci (tanpa beda huruf besar)',
      () async {
        final server = _Server()
          ..onSummary = () async => _json(_summary(withExtraVouchers: true));
        final controller = await loaded(server);

        controller.setVoucherKind('wholesale');
        expect(controller.filteredVouchers.map((v) => v.id), [3]);

        controller
          ..setVoucherKind(null)
          ..setQuery('  ONGKIR ');
        expect(controller.query, 'ongkir');
        expect(controller.filteredVouchers.map((v) => v.id), [2]);

        controller.setQuery('');
        expect(controller.filteredVouchers, hasLength(3));
      },
    );

    test('kata kunci juga menyaring riwayat yang sudah dimuat', () async {
      final server = _Server()
        ..onSummary = () async =>
            _json(_summary(transactions: [_tx(1), _tx(2), _tx(12)]));
      final controller = await loaded(server);

      controller.setQuery('entri 1');

      expect(controller.filteredHistory.map((e) => e.id), [1, 12]);
    });

    test('filter jenis riwayat meminta server lalu kembali ke semua', () async {
      final server = _Server()
        ..onSummary = (() async =>
            _json(_summary(transactions: [_tx(2), _tx(1)])))
        ..onHistory = (url) async => _json({
          'count': 1,
          'page': 1,
          'next_page': null,
          'results': [_tx(7, kind: 'redemption')],
        });
      final controller = await loaded(server);

      controller.setHistoryKind('redemption');
      await Future<void>.delayed(Duration.zero);

      expect(server.historyRequests.single.queryParameters, {
        'page': '1',
        'kind': 'redemption',
      });
      expect(controller.history.map((e) => e.id), [7]);

      controller.setHistoryKind(null);
      expect(controller.history.map((e) => e.id), [2, 1]);
      expect(server.historyRequests, hasLength(1));
    });
  });

  test('isRewardNetworkError membedakan koneksi dan penolakan server', () {
    expect(isRewardNetworkError(http.ClientException('x')), isTrue);
    expect(
      isRewardNetworkError(const ApiException(statusCode: 0, message: '')),
      isTrue,
    );
    expect(
      isRewardNetworkError(const ApiException(statusCode: 409, message: '')),
      isFalse,
    );
  });
}
