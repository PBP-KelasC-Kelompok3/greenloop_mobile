import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/widgets/gl_components.dart';
import '../../../shared/theme/greenloop_theme.dart';
import '../../auth/services/auth_service.dart';
import '../data/reward_service.dart';
import 'widgets/history_list.dart';
import 'widgets/owned_voucher_card.dart';
import 'widgets/points_card.dart';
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
    this.onOpenCatalog,
    super.key,
  });

  final AuthService? authService;

  /// Untuk test: service dengan klien HTTP tiruan.
  final RewardService? service;

  /// Dipanggil dari tombol "Pakai di Katalog" di M24.
  final VoidCallback? onOpenCatalog;

  @override
  State<WasteRewardPage> createState() => _WasteRewardPageState();
}

class _WasteRewardPageState extends State<WasteRewardPage> {
  late final RewardService _service =
      widget.service ??
      RewardService((widget.authService ?? defaultAuthService).apiClient);

  RewardSummary? _summary;
  String? _loadError;
  bool _loading = true;
  int? _redeemingId;
  bool _showAllHistory = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final summary = await _service.summary();
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _loadError = null;
        _loading = false;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = _messageFor(error);
        _loading = false;
      });
    }
  }

  Future<void> _retry() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    await _load();
  }

  String _messageFor(Exception error) => error is ApiException
      ? error.message
      : 'Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.';

  void _showMessage(String message) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _redeem(RewardVoucherOffer voucher) async {
    final summary = _summary;
    if (summary == null || _redeemingId != null) return;
    if (summary.balance < voucher.pointsCost) return;

    setState(() => _redeemingId = voucher.id);
    final RewardRedeemResult result;
    try {
      result = await _service.redeem(voucher.id);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _redeemingId = null);
      _showMessage(_messageFor(error));
      // Saldo atau status voucher mungkin berubah di server; samakan ulang.
      if (error is ApiException && error.statusCode == 409) _load();
      return;
    }
    if (!mounted) return;

    setState(() {
      _redeemingId = null;
      _summary = RewardSummary(
        balance: result.balance,
        pointsPerKg: summary.pointsPerKg,
        membership: result.membership,
        vouchers: summary.vouchers,
        ownedVouchers: [result.voucher, ...summary.ownedVouchers],
        transactions: [?result.transaction, ...summary.transactions],
      );
    });
    // Sinkronkan riwayat dan voucher dengan server tanpa menunggu.
    _load();

    final openCatalog = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x8008140D),
      builder: (_) => VoucherRedeemedSheet(
        voucher: voucher,
        owned: result.voucher,
        remainingPoints: result.balance,
      ),
    );
    if (openCatalog == true) widget.onOpenCatalog?.call();
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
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
                  onRefresh: _load,
                  child: _buildContent(summary),
                )
              : _loading
              ? const Center(
                  child: CircularProgressIndicator(
                    key: Key('reward-loading'),
                    color: GreenLoopColors.green700,
                  ),
                )
              : RewardLoadError(
                  message: _loadError ?? 'Data reward belum bisa dimuat.',
                  onRetry: _retry,
                ),
        ),
      ],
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
                      enabled:
                          _redeemingId == null &&
                          summary.balance >= voucher.pointsCost,
                      loading: _redeemingId == voucher.id,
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
