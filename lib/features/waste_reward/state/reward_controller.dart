import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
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
  RewardController(this._service);

  final RewardService _service;

  RewardStatus _status = RewardStatus.initial;
  RewardSummary? _summary;
  String? _error;
  int? _redeemingId;
  bool _disposed = false;

  RewardStatus get status => _status;
  RewardSummary? get summary => _summary;

  /// Pesan error pemuatan terakhir (null bila berhasil).
  String? get error => _error;

  /// Id voucher yang sedang ditukar, null bila tidak ada.
  int? get redeemingId => _redeemingId;

  bool get isRedeeming => _redeemingId != null;

  /// Tombol "Tukar" aktif: data ada, tidak sedang menukar, dan poin cukup.
  bool canRedeem(RewardVoucherOffer voucher) {
    final summary = _summary;
    return summary != null &&
        !isRedeeming &&
        summary.balance >= voucher.pointsCost;
  }

  /// Muat (atau muat ulang) data dari server. Mengembalikan pesan error bila
  /// gagal, supaya pemanggil (mis. pull-to-refresh) bisa menampilkannya.
  Future<String?> load() async {
    _status = _summary == null ? RewardStatus.loading : RewardStatus.refreshing;
    _error = null;
    _notify();
    try {
      _summary = await _service.summary();
      _status = RewardStatus.success;
    } on Exception catch (error) {
      _error = rewardErrorMessage(error);
      // Data lama tetap ditampilkan bila ada.
      _status = _summary == null ? RewardStatus.error : RewardStatus.success;
    }
    _notify();
    return _error;
  }

  /// Tukar poin menjadi voucher.
  Future<RedeemOutcome> redeem(RewardVoucherOffer voucher) async {
    final summary = _summary;
    if (summary == null || !canRedeem(voucher)) return const RedeemSkipped();

    _redeemingId = voucher.id;
    _notify();
    final RewardRedeemResult result;
    try {
      result = await _service.redeem(voucher.id);
    } on Exception catch (error) {
      _redeemingId = null;
      _notify();
      // Saldo atau status voucher mungkin berubah di server; samakan ulang.
      if (error is ApiException && error.statusCode == 409) load();
      return RedeemFailure(rewardErrorMessage(error));
    }

    _redeemingId = null;
    _summary = summary.copyWith(
      balance: result.balance,
      membership: result.membership,
      ownedVouchers: [result.voucher, ...summary.ownedVouchers],
      transactions: [?result.transaction, ...summary.transactions],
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
