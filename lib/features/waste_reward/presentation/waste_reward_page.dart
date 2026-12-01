import 'package:flutter/material.dart';

import '../../../core/widgets/gl_components.dart';
import '../../../shared/theme/greenloop_theme.dart';
import '../../auth/services/auth_service.dart';
import '../data/reward_cache.dart';
import '../data/reward_service.dart';
import '../state/reward_controller.dart';
import 'widgets/history_list.dart';
import 'widgets/owned_voucher_card.dart';
import 'widgets/points_card.dart';
import 'widgets/redeem_confirm_sheet.dart';
import 'widgets/reward_common.dart';
import 'widgets/voucher_offer_card.dart';
import 'widgets/voucher_redeemed_sheet.dart';

export 'widgets/voucher_redeemed_sheet.dart' show VoucherRedeemedSheet;

/// M07 · Waste & Reward (tab Reward Mitra).
///
/// Saldo, level, katalog voucher, voucher milik Mitra, dan riwayat poin
/// diambil dari `/api/rewards/`. Tukar voucher memanggil server, sehingga kode
/// yang tampil adalah kode asli yang diterima di kolom voucher checkout.
class WasteRewardPage extends StatefulWidget {
  const WasteRewardPage({
    this.authService,
    this.service,
    this.cache,
    this.onOpenCatalog,
    super.key,
  });

  final AuthService? authService;

  /// Untuk test: service dengan klien HTTP tiruan.
  final RewardService? service;

  /// Untuk test: cache offline pengganti shared_preferences.
  final RewardCache? cache;

  /// Dipanggil dari tombol "Pakai di Katalog" di M24.
  final VoidCallback? onOpenCatalog;

  @override
  State<WasteRewardPage> createState() => _WasteRewardPageState();
}

class _WasteRewardPageState extends State<WasteRewardPage> {
  late final AuthService _auth = widget.authService ?? defaultAuthService;
  late final RewardController _controller = RewardController(
    widget.service ?? RewardService(_auth.apiClient),
    cache: widget.cache ?? const SharedPreferencesRewardCache(),
    cacheKey: 'reward_summary_${_auth.currentUser?.user.id ?? 'guest'}',
  );

  /// State tampilan saja (bukan data), jadi cukup disimpan di halaman.
  bool _showAllHistory = false;

  @override
  void initState() {
    super.initState();
    _controller.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _refresh() async {
    final error = await _controller.load();
    if (error != null && mounted) _showMessage(error);
  }

  Future<T?> _sheet<T>(Widget child) => showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x8008140D),
    builder: (_) => child,
  );

  /// Alur tukar: konfirmasi → proses (optimistic) → sheet berhasil.
  Future<void> _redeem(RewardVoucherOffer voucher) async {
    final balance = _controller.summary?.balance;
    if (balance == null || !_controller.canRedeem(voucher)) return;
    final confirmed = await _sheet<bool>(
      RedeemConfirmSheet(voucher: voucher, balance: balance),
    );
    if (confirmed != true || !mounted) return;

    final outcome = await _controller.redeem(voucher);
    if (!mounted) return;
    switch (outcome) {
      case RedeemSkipped():
        return;
      case RedeemFailure(:final message):
        _showMessage(message);
      case RedeemSuccess(:final result):
        final openCatalog = await _sheet<bool>(
          VoucherRedeemedSheet(
            voucher: voucher,
            owned: result.voucher,
            remainingPoints: result.balance,
          ),
        );
        if (openCatalog == true) widget.onOpenCatalog?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final summary = _controller.summary;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GLScreenHeader(
              title: 'Waste & Reward',
              subtitle:
                  '1 kg terverifikasi = ${summary?.pointsPerKg ?? 5} Waste Points',
            ),
            Expanded(
              child: summary != null
                  ? RefreshIndicator(
                      color: GreenLoopColors.green700,
                      onRefresh: _refresh,
                      child: _buildContent(summary),
                    )
                  : _controller.status == RewardStatus.error
                  ? RewardLoadError(
                      message:
                          _controller.error ?? 'Data reward belum bisa dimuat.',
                      onRetry: _controller.load,
                    )
                  : const Center(
                      child: CircularProgressIndicator(
                        key: Key('reward-loading'),
                        color: GreenLoopColors.green700,
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildContent(RewardSummary summary) {
    final transactions = summary.transactions;
    final history = _showAllHistory
        ? transactions
        : transactions.take(2).toList();
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      children: [
        if (_controller.cachedAt case final savedAt?) ...[
          RewardOfflineBanner(savedAt: savedAt, offline: _controller.isOffline),
          const SizedBox(height: 12),
        ],
        RewardPointsCard(
          balance: summary.balance,
          membership: summary.membership,
        ),
        const SizedBox(height: 12),
        const RewardSectionTitle(
          title: 'Tukar Poin jadi Voucher',
          trailing: Text(
            'Berlaku 30 hari',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: GreenLoopColors.textMuted,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (summary.vouchers.isEmpty)
          const RewardEmptyNote('Belum ada voucher yang bisa ditukar saat ini.')
        else
          SingleChildScrollView(
            key: const Key('voucher-catalog'),
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, voucher) in summary.vouchers.indexed) ...[
                    if (i > 0) const SizedBox(width: 10),
                    VoucherOfferCard(
                      voucher: voucher,
                      enabled: _controller.canRedeem(voucher),
                      loading: _controller.redeemingId == voucher.id,
                      onRedeem: () => _redeem(voucher),
                    ),
                  ],
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        const RewardSectionTitle(title: 'Voucher Saya'),
        const SizedBox(height: 12),
        if (summary.ownedVouchers.isEmpty)
          const RewardEmptyNote(
            'Belum ada voucher. Tukar Waste Points-mu di atas untuk '
            'mendapatkan potongan belanja.',
          )
        else
          for (final owned in summary.ownedVouchers) ...[
            OwnedVoucherCard(voucher: owned),
            const SizedBox(height: 8),
          ],
        const SizedBox(height: 4),
        RewardSectionTitle(
          title: 'Riwayat Poin',
          trailing: transactions.length > 2
              ? GestureDetector(
                  onTap: () =>
                      setState(() => _showAllHistory = !_showAllHistory),
                  child: Text(
                    _showAllHistory ? 'Ringkas' : 'Lihat semua',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: GreenLoopColors.green700,
                    ),
                  ),
                )
              : null,
        ),
        const SizedBox(height: 12),
        if (history.isEmpty)
          const RewardEmptyNote(
            'Belum ada riwayat poin. Poin masuk setelah setoran limbahmu '
            'terverifikasi dan ditimbang kurir.',
          )
        else
          RewardHistoryCard(entries: history),
      ],
    );
  }
}
