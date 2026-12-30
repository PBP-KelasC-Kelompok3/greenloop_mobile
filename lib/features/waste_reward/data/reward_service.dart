import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/network/api_client.dart';
import '../../../shared/format_labels.dart';

/// Ambang level, sama dengan `MEMBERSHIP_THRESHOLDS` di backend
/// (`waste_reward/points.py`). Dipakai hanya sebagai cadangan bila respons
/// server belum menyertakan objek `membership`.
const rewardTierThresholds = <String, int>{
  'Bronze': 0,
  'Silver': 1000,
  'Gold': 3000,
  'Platinum': 5000,
};

const _nextTier = <String, String>{
  'Bronze': 'Silver',
  'Silver': 'Gold',
  'Gold': 'Platinum',
};

int _int(Object? value, [int fallback = 0]) => switch (value) {
  final int v => v,
  final num v => v.toInt(),
  final String v => int.tryParse(v) ?? fallback,
  _ => fallback,
};

double? _double(Object? value) => switch (value) {
  final num v => v.toDouble(),
  // DRF mengirim DecimalField sebagai string, mis. "35.2".
  final String v => double.tryParse(v),
  _ => null,
};

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toLocal() : null;

List<Map<String, dynamic>> _list(Object? value) =>
    value is List ? value.whereType<Map<String, dynamic>>().toList() : const [];

/// Jumlah produk minimal agar pesanan dihitung grosir B2B (sama dengan server).
const rewardWholesaleMinItems = 24;

class RewardMembership {
  const RewardMembership({
    required this.tier,
    required this.nextTier,
    required this.nextThreshold,
    required this.pointsToNext,
    required this.progress,
    required this.isMaxLevel,
  });

  final String tier;
  final String nextTier;
  final int nextThreshold;
  final int pointsToNext;

  /// Persentase 0–100 menuju [nextTier].
  final int progress;
  final bool isMaxLevel;

  /// Hitung level dari total poin yang pernah diperoleh, bukan saldo yang
  /// dapat berkurang ketika Mitra menukar voucher.
  factory RewardMembership.fromBalance(int lifetimePoints) {
    var tier = 'Bronze';
    for (final entry in rewardTierThresholds.entries) {
      if (lifetimePoints >= entry.value) tier = entry.key;
    }
    final next = _nextTier[tier];
    if (next == null) {
      return RewardMembership(
        tier: tier,
        nextTier: tier,
        nextThreshold: rewardTierThresholds[tier]!,
        pointsToNext: 0,
        progress: 100,
        isMaxLevel: true,
      );
    }
    final start = rewardTierThresholds[tier]!;
    final threshold = rewardTierThresholds[next]!;
    final progress = ((lifetimePoints - start) / (threshold - start) * 100)
        .round();
    return RewardMembership(
      tier: tier,
      nextTier: next,
      nextThreshold: threshold,
      pointsToNext: (threshold - lifetimePoints).clamp(0, threshold),
      progress: progress.clamp(0, 100),
      isMaxLevel: false,
    );
  }

  factory RewardMembership.fromJson(Map<String, dynamic> json) =>
      RewardMembership(
        tier: json['tier'] as String? ?? 'Bronze',
        nextTier: json['next_tier'] as String? ?? 'Silver',
        nextThreshold: _int(json['next_threshold'], 1000),
        pointsToNext: _int(json['points_to_next']),
        progress: _int(json['progress']).clamp(0, 100),
        isMaxLevel: json['is_max_level'] as bool? ?? false,
      );

  /// Pakai objek `membership` dari server bila ada, selain itu hitung lokal
  /// dari [lifetimePoints] (total poin yang pernah didapat).
  factory RewardMembership.from(Object? json, int lifetimePoints) =>
      json is Map<String, dynamic>
      ? RewardMembership.fromJson(json)
      : RewardMembership.fromBalance(lifetimePoints);
}

/// Benefit satu level dari server: syarat total poin dan tarif poin per kg.
class RewardTierBenefit {
  const RewardTierBenefit({
    required this.tier,
    required this.threshold,
    required this.pointsPerKg,
  });

  final String tier;
  final int threshold;
  final int pointsPerKg;

  factory RewardTierBenefit.fromJson(Map<String, dynamic> json) =>
      RewardTierBenefit(
        tier: json['tier'] as String? ?? 'Bronze',
        threshold: _int(json['threshold']),
        pointsPerKg: _int(json['points_per_kg'], 5),
      );
}

class RewardVoucherOffer {
  const RewardVoucherOffer({
    required this.id,
    required this.code,
    required this.title,
    required this.kind,
    required this.valueLabel,
    required this.pointsCost,
    required this.description,
    required this.validDays,
    required this.canRedeem,
    this.minimumSubtotal = 0,
    this.minTier = 'Bronze',
    this.tierLocked = false,
  });

  final int id;
  final String code;
  final String title;

  /// `discount`, `shipping`, atau `wholesale`.
  final String kind;
  final String valueLabel;
  final int pointsCost;
  final String description;
  final int validDays;
  final bool canRedeem;

  /// Minimal belanja (Rp) agar voucher bisa dipakai saat checkout; 0 = tanpa.
  final int minimumSubtotal;

  /// Level minimal Mitra untuk menukar; `Bronze` = semua level.
  final String minTier;

  /// true bila level Mitra belum mencapai [minTier].
  final bool tierLocked;

  /// null bila voucher terbuka untuk semua level.
  String? get tierLabel => switch (minTier) {
    'Bronze' => null,
    'Platinum' => 'Khusus Platinum',
    _ => '$minTier ke atas',
  };

  bool get isWholesale => kind == 'wholesale';

  String get kindLabel => switch (kind) {
    'shipping' => 'Gratis Ongkir',
    'wholesale' => 'Diskon Grosir',
    _ => 'Diskon',
  };

  factory RewardVoucherOffer.fromJson(Map<String, dynamic> json) =>
      RewardVoucherOffer(
        id: _int(json['id']),
        code: json['code'] as String? ?? '',
        title: voucherTitleLabel(json['title'] as String? ?? ''),
        kind: json['kind'] as String? ?? 'discount',
        valueLabel: voucherValueLabel(json['value_label'] as String? ?? ''),
        pointsCost: _int(json['points_cost']),
        description: rupiahTextLabel(json['description'] as String? ?? ''),
        validDays: _int(json['valid_days'], 30),
        canRedeem: json['can_redeem'] as bool? ?? false,
        minimumSubtotal: _int(json['minimum_subtotal']),
        minTier: json['min_tier'] as String? ?? 'Bronze',
        tierLocked: json['tier_locked'] as bool? ?? false,
      );
}

class OwnedRewardVoucher {
  const OwnedRewardVoucher({
    required this.id,
    required this.code,
    required this.title,
    required this.valueLabel,
    required this.kind,
    required this.pointsSpent,
    required this.available,
    this.acquiredAt,
    this.expiresAt,
    this.usedAt,
    this.pending = false,
    this.minimumSubtotal = 0,
  });

  /// Voucher sementara yang tampil seketika saat tombol Tukar ditekan
  /// (optimistic UI), sebelum server mengirim kode aslinya.
  factory OwnedRewardVoucher.pending(RewardVoucherOffer offer) =>
      OwnedRewardVoucher(
        id: -offer.id,
        code: '',
        title: offer.title,
        valueLabel: offer.valueLabel,
        kind: offer.kind,
        pointsSpent: offer.pointsCost,
        available: false,
        pending: true,
        minimumSubtotal: offer.minimumSubtotal,
      );

  final int id;

  /// true selama penukaran masih diproses server.
  final bool pending;

  /// Kode yang dimasukkan Mitra di kolom voucher saat checkout.
  final String code;
  final String title;
  final String valueLabel;
  final String kind;
  final int pointsSpent;
  final bool available;
  final DateTime? acquiredAt;
  final DateTime? expiresAt;
  final DateTime? usedAt;

  /// Minimal belanja (Rp) saat checkout; 0 = tanpa syarat.
  final int minimumSubtotal;

  bool get isUsed => usedAt != null;

  factory OwnedRewardVoucher.fromJson(Map<String, dynamic> json) =>
      OwnedRewardVoucher(
        id: _int(json['id']),
        code: json['code'] as String? ?? '',
        title: voucherTitleLabel(json['title'] as String? ?? ''),
        valueLabel: voucherValueLabel(json['value_label'] as String? ?? ''),
        kind: json['kind'] as String? ?? 'discount',
        pointsSpent: _int(json['points_spent']),
        available: json['available'] as bool? ?? false,
        acquiredAt: _date(json['acquired_at']),
        expiresAt: _date(json['expires_at']),
        usedAt: _date(json['used_at']),
        minimumSubtotal: _int(json['minimum_subtotal']),
      );
}

class RewardTransaction {
  const RewardTransaction({
    required this.id,
    required this.kind,
    required this.pointsDelta,
    required this.balanceAfter,
    required this.description,
    this.weightKg,
    this.createdAt,
  });

  final int id;

  /// `pickup` (setoran limbah) atau `redemption` (tukar voucher).
  final String kind;
  final int pointsDelta;
  final int balanceAfter;
  final String description;
  final double? weightKg;
  final DateTime? createdAt;

  bool get isCredit => pointsDelta >= 0;

  factory RewardTransaction.fromJson(Map<String, dynamic> json) =>
      RewardTransaction(
        id: _int(json['id']),
        kind: json['kind'] as String? ?? 'pickup',
        pointsDelta: _int(json['points_delta']),
        balanceAfter: _int(json['balance_after']),
        description: rewardDescriptionLabel(
          json['description'] as String? ?? '',
        ),
        weightKg: _double(json['weight_kg']),
        createdAt: _date(json['created_at']),
      );
}

class RewardSummary {
  const RewardSummary({
    required this.balance,
    required this.lifetimePoints,
    required this.pointsPerKg,
    required this.membership,
    required this.vouchers,
    required this.ownedVouchers,
    required this.transactions,
    this.tierBenefits = const [],
    this.transactionsCount,
    this.transactionsNextPage,
  });

  final int balance;

  /// Total poin yang pernah didapat; tidak berkurang saat voucher ditukar.
  final int lifetimePoints;
  /// Tarif poin per kilogram untuk level Mitra saat ini.
  final int pointsPerKg;

  /// Benefit semua level; kosong bila server belum mengirimnya.
  final List<RewardTierBenefit> tierBenefits;
  final RewardMembership membership;
  final List<RewardVoucherOffer> vouchers;
  final List<OwnedRewardVoucher> ownedVouchers;

  /// Halaman pertama riwayat poin.
  final List<RewardTransaction> transactions;

  /// Jumlah seluruh riwayat di server; null bila server belum mengirimnya.
  final int? transactionsCount;

  /// Nomor halaman riwayat berikutnya; null bila sudah habis.
  final int? transactionsNextPage;

  RewardSummary copyWith({
    int? balance,
    int? lifetimePoints,
    RewardMembership? membership,
    List<OwnedRewardVoucher>? ownedVouchers,
    List<RewardTransaction>? transactions,
  }) => RewardSummary(
    balance: balance ?? this.balance,
    lifetimePoints: lifetimePoints ?? this.lifetimePoints,
    pointsPerKg: pointsPerKg,
    tierBenefits: tierBenefits,
    membership: membership ?? this.membership,
    vouchers: vouchers,
    ownedVouchers: ownedVouchers ?? this.ownedVouchers,
    transactions: transactions ?? this.transactions,
    transactionsCount: transactionsCount,
    transactionsNextPage: transactionsNextPage,
  );

  factory RewardSummary.fromJson(Map<String, dynamic> json) {
    final balance = _int(json['balance']);
    final transactions = _list(json['transactions'])
        .map(RewardTransaction.fromJson)
        .toList();
    // Utamakan total kumulatif dari API jika tersedia. Untuk API lama, hitung
    // dari ledger transaksi; saldo menjadi batas bawah jika riwayat kosong.
    final earnedFromLedger = transactions
        .where((entry) => entry.pointsDelta > 0)
        .fold<int>(0, (total, entry) => total + entry.pointsDelta);
    final lifetimePoints = _int(
      json['lifetime_points'] ??
          json['total_earned_points'] ??
          json['points_earned_total'],
      earnedFromLedger > balance ? earnedFromLedger : balance,
    );
    return RewardSummary(
      balance: balance,
      lifetimePoints: lifetimePoints,
      pointsPerKg: _int(json['points_per_kg'], 5),
      tierBenefits: _list(json['tier_benefits'])
          .map(RewardTierBenefit.fromJson)
          .toList(),
      // Server sudah menghitung level dari total poin kumulatif; hitung lokal
      // (dari total poin, bukan saldo) hanya bila server belum mengirimnya.
      membership: RewardMembership.from(json['membership'], lifetimePoints),
      vouchers: _list(json['vouchers'])
          .map(RewardVoucherOffer.fromJson)
          .toList(),
      ownedVouchers: _list(json['owned_vouchers'])
          .map(OwnedRewardVoucher.fromJson)
          .toList(),
      transactions: transactions,
      transactionsCount: json['transactions_count'] is int
          ? json['transactions_count'] as int
          : null,
      transactionsNextPage: json['transactions_next_page'] is int
          ? json['transactions_next_page'] as int
          : null,
    );
  }
}

/// Format kode voucher buatan server: "GLV-" + 8–12 huruf/angka.
final voucherCodePattern = RegExp(r'^GLV-[A-Z0-9]{8,12}$');

/// Hasil `/api/rewards/vouchers/check/`.
class VoucherCheckResult {
  const VoucherCheckResult({
    required this.status,
    required this.message,
    required this.voucher,
  });

  /// `active`, `used`, atau `expired`.
  final String status;
  final String message;
  final OwnedRewardVoucher voucher;

  bool get isActive => status == 'active';

  factory VoucherCheckResult.fromJson(Map<String, dynamic> json) =>
      VoucherCheckResult(
        status: json['status'] as String? ?? 'expired',
        message: json['detail'] as String? ?? '',
        voucher: OwnedRewardVoucher.fromJson(
          json['voucher'] as Map<String, dynamic>? ?? const {},
        ),
      );
}

/// Satu halaman `/api/rewards/transactions/`.
class RewardHistoryPage {
  const RewardHistoryPage({
    required this.count,
    required this.page,
    required this.results,
    this.nextPage,
  });

  final int count;
  final int page;
  final int? nextPage;
  final List<RewardTransaction> results;

  factory RewardHistoryPage.fromJson(Map<String, dynamic> json) =>
      RewardHistoryPage(
        count: _int(json['count']),
        page: _int(json['page'], 1),
        nextPage: json['next_page'] is int ? json['next_page'] as int : null,
        results: _list(json['results'])
            .map(RewardTransaction.fromJson)
            .toList(),
      );
}

class RewardRedeemResult {
  const RewardRedeemResult({
    required this.balance,
    this.lifetimePoints,
    required this.membership,
    required this.voucher,
    this.transaction,
  });

  final int balance;

  /// Total poin kumulatif dari server; null bila server belum mengirimnya.
  final int? lifetimePoints;
  final RewardMembership membership;
  final OwnedRewardVoucher voucher;

  /// Entri riwayat penukaran; null bila server belum mengirimkannya.
  final RewardTransaction? transaction;

  factory RewardRedeemResult.fromJson(Map<String, dynamic> json) {
    final balance = _int(json['balance']);
    final transaction = json['transaction'];
    final lifetime = json['lifetime_points'];
    final lifetimePoints = lifetime is num ? lifetime.toInt() : null;
    return RewardRedeemResult(
      balance: balance,
      lifetimePoints: lifetimePoints,
      // Penukaran tidak mengurangi total poin, jadi level tidak turun.
      membership: RewardMembership.from(
        json['membership'],
        lifetimePoints ?? balance,
      ),
      voucher: OwnedRewardVoucher.fromJson(
        json['voucher'] as Map<String, dynamic>? ?? const {},
      ),
      transaction: transaction is Map<String, dynamic>
          ? RewardTransaction.fromJson(transaction)
          : null,
    );
  }
}

/// Akses API Waste & Reward (`/api/rewards/`) untuk akun Mitra.
class RewardService {
  RewardService(this._api);

  final ApiClient _api;

  static const _base = '/api/rewards/';

  /// Batas tunggu tiap request; lewat dari ini dianggap tidak ada koneksi.
  static const timeout = Duration(seconds: 15);

  /// Respons mentah dashboard reward (disimpan apa adanya untuk cache offline).
  Future<Map<String, dynamic>> summaryJson() async =>
      _decode(await _api.get(_base).timeout(timeout));

  /// Saldo, level, katalog voucher, voucher milik Mitra, dan riwayat poin.
  Future<RewardSummary> summary() async =>
      RewardSummary.fromJson(await summaryJson());

  /// Riwayat poin per halaman (20 entri), opsional difilter `pickup` atau
  /// `redemption`.
  Future<RewardHistoryPage> transactions({int page = 1, String? kind}) async {
    final query = Uri(queryParameters: {'page': '$page', 'kind': ?kind}).query;
    return RewardHistoryPage.fromJson(
      _decode(await _api.get('${_base}transactions/?$query').timeout(timeout)),
    );
  }

  /// Cek status voucher milik Mitra tanpa memakainya. Kode tak dikenal (404)
  /// atau format salah (400) dilempar sebagai [ApiException].
  Future<VoucherCheckResult> checkVoucher(String code) async {
    final query = Uri(queryParameters: {'code': code}).query;
    return VoucherCheckResult.fromJson(
      _decode(
        await _api.get('${_base}vouchers/check/?$query').timeout(timeout),
      ),
    );
  }

  /// Tukar poin menjadi voucher. Melempar [ApiException] dengan pesan server,
  /// mis. status 409 saat poin belum cukup.
  Future<RewardRedeemResult> redeem(int voucherId) async =>
      RewardRedeemResult.fromJson(
        _decode(await _api.post('${_base}redeem/$voucherId/').timeout(timeout)),
      );

  Map<String, dynamic> _decode(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException.fromResponse(response);
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is Map<String, dynamic>) return decoded;
    throw ApiException(
      statusCode: response.statusCode,
      message: 'Format respons reward dari server tidak dikenali.',
    );
  }
}
