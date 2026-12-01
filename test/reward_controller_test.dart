import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/core/network/session_cookie_store.dart';
import 'package:greenloop_mobile/features/waste_reward/data/reward_service.dart';
import 'package:greenloop_mobile/features/waste_reward/state/reward_controller.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _summary({int balance = 1000}) => {
  'balance': balance,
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
  ],
  'owned_vouchers': <Object>[],
  'transactions': <Object>[],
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
    controller.summary!.vouchers.single;

void main() {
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
