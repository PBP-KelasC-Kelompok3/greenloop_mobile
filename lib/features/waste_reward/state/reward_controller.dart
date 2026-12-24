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

/// Hasil cek kode voucher: [result] bila ditemukan, selain itu [error].
typedef VoucherCheckOutcome = ({VoucherCheckResult? result, String? error});

/// Error koneksi (tidak sampai ke server), bukan penolakan dari server.
bool isRewardNetworkError(Object error) =>
    error is! ApiException || error.statusCode == 0;

/// Pesan yang ditampilkan ke pengguna untuk sebuah error.
String rewardErrorMessage(Object error) {
  if (isRewardNetworkError(error)) {
    return 'Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.';
  }
  final apiError = error as ApiException;
  // 429 dari rate limit server (pesan bawaan DRF berbahasa Inggris).
  if (apiError.statusCode == 429) {
    return 'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.';
  }
  return apiError.message;
}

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

  // Riwayat poin (infinite scroll, opsional difilter per jenis).
  List<RewardTransaction> _history = const [];
  int? _historyCount;
  int? _historyNextPage;
  String? _historyKind;
  bool _historyLoading = false;
  String? _historyError;
  int _historyRequest = 0;

  // Pencarian dan filter katalog (di perangkat).
  String _query = '';
  String? _voucherKind;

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

  /// Riwayat poin yang sudah dimuat (sesuai [historyKind]).
  List<RewardTransaction> get history => _history;

  /// Jumlah seluruh riwayat (sesuai filter) di server, bila diketahui.
  int? get historyCount => _historyCount;

  /// Masih ada halaman riwayat berikutnya di server.
  bool get hasMoreHistory => _historyNextPage != null;

  /// Sedang memuat halaman riwayat (berikutnya atau hasil filter).
  bool get isLoadingHistory => _historyLoading;

  /// Pesan error pemuatan riwayat terakhir.
  String? get historyError => _historyError;

  /// Filter jenis riwayat: null (semua), `pickup`, atau `redemption`.
  String? get historyKind => _historyKind;

  /// Kata kunci pencarian (sudah dirapikan, huruf kecil).
  String get query => _query;

  /// Filter jenis voucher katalog: null (semua), `discount`, `shipping`,
  /// atau `wholesale`.
  String? get voucherKind => _voucherKind;

  bool _matches(Iterable<String> fields) =>
      _query.isEmpty ||
      fields.any((field) => field.toLowerCase().contains(_query));

  /// Katalog voucher sesuai pencarian dan filter jenis.
  List<RewardVoucherOffer> get filteredVouchers => [
    for (final voucher in _summary?.vouchers ?? const <RewardVoucherOffer>[])
      if ((_voucherKind == null || voucher.kind == _voucherKind) &&
          _matches([
            voucher.title,
            voucher.valueLabel,
            voucher.description,
            voucher.kindLabel,
          ]))
        voucher,
  ];

  /// Voucher milik Mitra sesuai pencarian (judul, nilai, atau kode).
  List<OwnedRewardVoucher> get filteredOwnedVouchers => [
    for (final owned in _summary?.ownedVouchers ?? const <OwnedRewardVoucher>[])
      if (owned.pending ||
          _matches([owned.title, owned.valueLabel, owned.code]))
        owned,
  ];

  /// Riwayat yang sudah dimuat, sesuai pencarian.
  List<RewardTransaction> get filteredHistory => [
    for (final entry in _history)
      if (_matches([entry.description])) entry,
  ];

  /// Ubah kata kunci pencarian. Pemanggil (kolom cari) sudah men-debounce.
  void setQuery(String value) {
    final query = value.trim().toLowerCase();
    if (query == _query) return;
    _query = query;
    _notify();
  }

  void setVoucherKind(String? kind) {
    if (kind == _voucherKind) return;
    _voucherKind = kind;
    _notify();
  }

  /// Filter riwayat per jenis lewat server (`?kind=`), lalu muat dari
  /// halaman pertama.
  void setHistoryKind(String? kind) {
    if (kind == _historyKind) return;
    _historyKind = kind;
    _resetHistory();
    _notify();
  }

  /// Tombol "Tukar" aktif: data ada, online, tidak sedang menukar, level
  /// memenuhi syarat, dan poin cukup.
  bool canRedeem(RewardVoucherOffer voucher) {
    final summary = _summary;
    return summary != null &&
        !_offline &&
        !isRedeeming &&
        !voucher.tierLocked &&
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
      _resetHistory();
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
      _resetHistory();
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
    // Level dihitung dari total poin kumulatif, jadi hanya saldo yang turun.
    _summary = before.copyWith(
      balance: optimisticBalance,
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
      lifetimePoints: result.lifetimePoints,
      // Server lama tanpa lifetime_points: pertahankan level sebelumnya.
      membership: result.lifetimePoints == null
          ? before.membership
          : result.membership,
      ownedVouchers: [result.voucher, ...before.ownedVouchers],
      transactions: [?result.transaction, ...before.transactions],
    );
    final transaction = result.transaction;
    if (transaction != null &&
        (_historyKind == null || _historyKind == transaction.kind)) {
      _history = [transaction, ..._history];
      _historyCount = (_historyCount ?? 0) + 1;
    }
    _notify();
    // Sinkronkan riwayat dan voucher dengan server tanpa menunggu.
    load();
    return RedeemSuccess(result);
  }

  /// Cek kode voucher ke server (tidak memakai voucher).
  Future<VoucherCheckOutcome> checkVoucherCode(String code) async {
    try {
      final result = await _service.checkVoucher(code.trim().toUpperCase());
      return (result: result, error: null);
    } on Exception catch (error) {
      return (result: null, error: rewardErrorMessage(error));
    }
  }

  /// Kembalikan riwayat ke halaman pertama dari ringkasan (tanpa filter),
  /// atau muat ulang halaman pertama hasil filter.
  void _resetHistory() {
    _historyRequest++;
    _historyLoading = false;
    _historyError = null;
    final summary = _summary;
    if (_historyKind != null) {
      _history = const [];
      _historyNextPage = 1;
      _historyCount = null;
      loadMoreHistory();
      return;
    }
    _history = summary?.transactions ?? const [];
    _historyCount = summary?.transactionsCount;
    _historyNextPage = summary?.transactionsNextPage;
  }

  /// Muat halaman riwayat berikutnya (dipanggil saat daftar digulir ke bawah).
  Future<void> loadMoreHistory() async {
    final page = _historyNextPage;
    if (page == null || _historyLoading || _offline) return;
    final request = ++_historyRequest;
    _historyLoading = true;
    _historyError = null;
    _notify();
    try {
      final result = await _service.transactions(
        page: page,
        kind: _historyKind,
      );
      if (request != _historyRequest) return; // filter sudah berganti
      final seen = {for (final entry in _history) entry.id};
      _history = [
        ..._history,
        ...result.results.where((entry) => seen.add(entry.id)),
      ];
      _historyCount = result.count;
      _historyNextPage = result.nextPage;
    } on Exception catch (error) {
      if (request != _historyRequest) return;
      _historyError = rewardErrorMessage(error);
    }
    _historyLoading = false;
    _notify();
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
