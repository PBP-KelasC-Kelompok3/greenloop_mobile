import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../data/reward_cache.dart';
import '../data/reward_service.dart';

/// Status pemuatan halaman Waste & Reward.
enum RewardStatus {
  /// Belum pernah memuat.
  initial,

  /// Memuat pertama kali, belum ada data untuk ditampilkan.
  loading,

  /// Data tampil.
  success,

  /// Data lama tetap tampil sambil mengambil data terbaru.
  refreshing,

  /// Gagal memuat dan tidak ada data untuk ditampilkan.
  error,
}

/// Hasil [RewardController.redeem].
sealed class RedeemOutcome {
  const RedeemOutcome();
}

class RedeemSuccess extends RedeemOutcome {
  const RedeemSuccess(this.result);

  final RewardRedeemResult result;
}

class RedeemFailure extends RedeemOutcome {
  const RedeemFailure(this.message);

  final String message;
}

/// Tukar tidak dijalankan (poin kurang, sedang ada penukaran lain, dsb.).
class RedeemSkipped extends RedeemOutcome {
  const RedeemSkipped();
}

/// Error koneksi (tidak sampai ke server), bukan penolakan dari server.
bool isRewardNetworkError(Object error) =>
    error is! ApiException || error.statusCode == 0;

/// Pesan yang ditampilkan ke pengguna untuk sebuah error.
String rewardErrorMessage(Object error) => isRewardNetworkError(error)
    ? 'Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.'
    : (error as ApiException).message;

/// State halaman Waste & Reward. Halaman hanya membaca state ini dan memanggil
/// aksinya; semua akses ke [RewardService] lewat sini.
class RewardController extends ChangeNotifier {
  RewardController(
    this._service, {
    RewardCache? cache,
    this.cacheKey = 'reward_summary',
    DateTime Function()? clock,
  }) : _cache = cache, // ignore: prefer_initializing_formals
       _clock = clock ?? DateTime.now;

  final RewardService _service;
  final RewardCache? _cache;
  final DateTime Function() _clock;

  /// Kunci cache; sertakan id akun supaya data antar-akun tidak tercampur.
  final String cacheKey;

  RewardStatus _status = RewardStatus.initial;
  RewardSummary? _summary;
  String? _error;
  int? _redeemingId;
  DateTime? _cachedAt;
  bool _offline = false;
  bool _disposed = false;

  RewardStatus get status => _status;
  RewardSummary? get summary => _summary;

  /// Pesan error pemuatan terakhir (null bila berhasil).
  String? get error => _error;

  /// Id voucher yang sedang ditukar, null bila tidak ada.
  int? get redeemingId => _redeemingId;

  bool get isRedeeming => _redeemingId != null;

  /// Waktu data yang sedang tampil disimpan, bila data berasal dari cache
  /// (belum berhasil diperbarui dari server). Null bila data segar.
  DateTime? get cachedAt => _cachedAt;

  /// Server tidak terjangkau dan yang tampil adalah data cache.
  bool get isOffline => _offline;

  /// Tombol "Tukar" aktif: data ada, online, tidak sedang menukar, dan poin
  /// cukup.
  bool canRedeem(RewardVoucherOffer voucher) {
    final summary = _summary;
    return summary != null &&
        !_offline &&
        !isRedeeming &&
        summary.balance >= voucher.pointsCost;
  }

  /// Muat (atau muat ulang) data dari server. Mengembalikan pesan error bila
  /// gagal, supaya pemanggil (mis. pull-to-refresh) bisa menampilkannya.
  ///
  /// Saat pertama kali, data cache (bila ada) langsung ditampilkan sementara
  /// data terbaru diambil dari server.
  Future<String?> load() async {
    if (_summary == null) await _restoreCache();
    _status = _summary == null ? RewardStatus.loading : RewardStatus.refreshing;
    _error = null;
    _notify();
    try {
      final json = await _service.summaryJson();
      _summary = RewardSummary.fromJson(json);
      _cachedAt = null;
      _offline = false;
      _status = RewardStatus.success;
      _saveCache(json);
    } on Exception catch (error) {
      _error = rewardErrorMessage(error);
      _offline = _summary != null && isRewardNetworkError(error);
      // Data lama (atau cache) tetap ditampilkan bila ada.
      _status = _summary == null ? RewardStatus.error : RewardStatus.success;
    }
    _notify();
    return _error;
  }

  Future<void> _restoreCache() async {
    final cache = _cache;
    if (cache == null) return;
    try {
      final cached = await cache.read(cacheKey);
      if (cached == null || _summary != null) return;
      _summary = RewardSummary.fromJson(cached.json);
      _cachedAt = cached.savedAt;
    } on Object {
      // Cache rusak atau penyimpanan tidak tersedia: abaikan, ambil dari server.
    }
  }

  Future<void> _saveCache(Map<String, dynamic> json) async {
    try {
      await _cache?.write(cacheKey, json, _clock());
    } on Object {
      // Gagal menyimpan cache tidak boleh mengganggu tampilan.
    }
  }

  /// Tukar poin menjadi voucher secara optimistic: saldo langsung berkurang
  /// dan voucher "Memproses..." langsung tampil. Bila server menolak atau
  /// koneksi gagal, tampilan dikembalikan ke keadaan sebelum menukar.
  Future<RedeemOutcome> redeem(RewardVoucherOffer voucher) async {
    final before = _summary;
    if (before == null || !canRedeem(voucher)) return const RedeemSkipped();

    final optimisticBalance = before.balance - voucher.pointsCost;
    _redeemingId = voucher.id;
    _summary = before.copyWith(
      balance: optimisticBalance,
      membership: RewardMembership.fromBalance(optimisticBalance),
      ownedVouchers: [
        OwnedRewardVoucher.pending(voucher),
        ...before.ownedVouchers,
      ],
    );
    _notify();

    final RewardRedeemResult result;
    try {
      result = await _service.redeem(voucher.id);
    } on Exception catch (error) {
      _redeemingId = null;
      _summary = before; // rollback
      _notify();
      // Saldo atau status voucher mungkin berubah di server; samakan ulang.
      if (error is ApiException && error.statusCode == 409) load();
      return RedeemFailure(rewardErrorMessage(error));
    }

    _redeemingId = null;
    _summary = before.copyWith(
      balance: result.balance,
      membership: result.membership,
      ownedVouchers: [result.voucher, ...before.ownedVouchers],
      transactions: [?result.transaction, ...before.transactions],
    );
    _notify();
    // Sinkronkan riwayat dan voucher dengan server tanpa menunggu.
    load();
    return RedeemSuccess(result);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
