import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/network/api_client.dart';
import '../../../core/widgets/gl_components.dart';
import '../../../core/widgets/greenloop_widgets.dart';
import '../../../shared/dummy/dummy_data.dart' show formatThousands;
import '../../../shared/theme/greenloop_theme.dart';
import '../../auth/services/auth_service.dart';
import '../data/reward_service.dart';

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
        lifetimePoints: summary.lifetimePoints,
        pointsPerKg: summary.pointsPerKg,
        // Penukaran mengurangi saldo, tetapi level tetap berdasarkan total
        // poin yang pernah terkumpul.
        membership: summary.membership,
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
              : _LoadError(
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
        _PointsCard(
          balance: summary.balance,
          lifetimePoints: summary.lifetimePoints,
          membership: summary.membership,
        ),
        const SizedBox(height: 12),
        const _SectionTitle(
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
          const _EmptyNote('Belum ada voucher yang bisa ditukar saat ini.')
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
                    _VoucherOfferCard(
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
        const _SectionTitle(title: 'Voucher Saya'),
        const SizedBox(height: 12),
        if (summary.ownedVouchers.isEmpty)
          const _EmptyNote(
            'Belum ada voucher. Tukar Waste Points-mu di atas untuk '
            'mendapatkan potongan belanja.',
          )
        else
          for (final owned in summary.ownedVouchers) ...[
            _OwnedVoucherCard(voucher: owned),
            const SizedBox(height: 8),
          ],
        const SizedBox(height: 4),
        _SectionTitle(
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
          const _EmptyNote(
            'Belum ada riwayat poin. Poin masuk setelah setoran limbahmu '
            'terverifikasi dan ditimbang kurir.',
          )
        else
          _HistoryCard(entries: history),
      ],
    );
  }
}

/// "26 Sep" atau "18 Des 2026".
String formatShortDate(DateTime date, {bool withYear = false}) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
  final text = '${date.day} ${months[date.month - 1]}';
  return withYear ? '$text ${date.year}' : text;
}

TextStyle _text(double size, FontWeight weight,
        {Color color = GreenLoopColors.textInk, double height = 1.5}) =>
    GreenLoopTypography.style(size, weight, color: color, height: height);

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: _text(15, FontWeight.w700, color: GreenLoopColors.green900),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GreenLoopColors.cardBorder),
      ),
      child: Text(
        message,
        style: _text(12, FontWeight.w400, color: GreenLoopColors.textMuted),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.cloudOff,
                size: 36, color: GreenLoopColors.textMuted),
            const SizedBox(height: 12),
            Text(
              'Data reward belum bisa dimuat',
              textAlign: TextAlign.center,
              style: _text(15, FontWeight.w700, color: GreenLoopColors.green900),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              key: const Key('reward-error'),
              textAlign: TextAlign.center,
              style: _text(12, FontWeight.w400, color: GreenLoopColors.textMuted),
            ),
            const SizedBox(height: 16),
            GreenLoopButton(label: 'Coba Lagi', onPressed: onRetry),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Kartu saldo poin
// ---------------------------------------------------------------------------

class _PointsCard extends StatelessWidget {
  const _PointsCard({
    required this.balance,
    required this.lifetimePoints,
    required this.membership,
  });

  final int balance;
  final int lifetimePoints;
  final RewardMembership membership;

  @override
  Widget build(BuildContext context) {
    final tiers = rewardTierThresholds.entries.toList();
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        color: GreenLoopColors.green900,
        child: Stack(
          children: [
            const Positioned(right: -30, top: -50, child: GLDecorCircle()),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Saldo tersedia',
                          style: _text(13, FontWeight.w400,
                              color: Colors.white),
                        ),
                      ),
                      GLStatusBadge(
                        label: 'Level ${membership.tier}',
                        tone: GLTone.lime,
                        fontSize: 11,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        formatThousands(balance),
                        key: const Key('points-balance'),
                        style: _text(32, FontWeight.w700,
                            color: GreenLoopColors.lime, height: 1.2),
                      ),
                      const SizedBox(width: 6),
                      Text('poin',
                          style: _text(14, FontWeight.w500,
                              color: Colors.white)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          membership.isMaxLevel
                              ? 'Level tertinggi tercapai'
                              : '${formatThousands(membership.pointsToNext)} '
                                    'poin lagi ke ${membership.nextTier}',
                          style: _text(12, FontWeight.w400,
                              color: Colors.white),
                        ),
                      ),
                      Text(
                        '${formatThousands(lifetimePoints)} / '
                        '${formatThousands(membership.nextThreshold)} terkumpul',
                        style: _text(12, FontWeight.w600,
                            color: GreenLoopColors.lime),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GLProgressBar(value: membership.progress / 100),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (var i = 0; i < tiers.length; i++)
                        Expanded(
                          child: Text(
                            '${tiers[i].key} · '
                            '${formatThousands(tiers[i].value)}',
                            textAlign: i == 0
                                ? TextAlign.start
                                : i == tiers.length - 1
                                    ? TextAlign.end
                                    : TextAlign.center,
                            style: tiers[i].key == membership.tier
                                ? _text(10, FontWeight.w600,
                                    color: GreenLoopColors.lime)
                                : _text(10, FontWeight.w400,
                                    color: Colors.white),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Katalog voucher
// ---------------------------------------------------------------------------

class _VoucherOfferCard extends StatelessWidget {
  const _VoucherOfferCard({
    required this.voucher,
    required this.enabled,
    required this.loading,
    required this.onRedeem,
  });

  final RewardVoucherOffer voucher;
  final bool enabled;
  final bool loading;
  final VoidCallback onRedeem;

  @override
  Widget build(BuildContext context) {
    final premium = voucher.isWholesale;
    final accent = premium ? GreenLoopColors.lime : GreenLoopColors.green700;
    final active = enabled || loading;
    return Container(
      width: 170,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GreenLoopColors.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            color: premium ? GreenLoopColors.green900 : GreenLoopColors.green100,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(LucideIcons.ticket, size: 13, color: accent),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        voucher.kindLabel,
                        overflow: TextOverflow.ellipsis,
                        style: _text(10, FontWeight.w500, color: accent),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  voucher.valueLabel,
                  style: _text(17, FontWeight.w700,
                      color: premium
                          ? GreenLoopColors.lime
                          : GreenLoopColors.green900,
                      height: 1.3),
                ),
                if (voucher.description.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    voucher.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _text(10, FontWeight.w400,
                        color: premium
                            ? Colors.white
                            : GreenLoopColors.textMuted,
                        height: 1.3),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${formatThousands(voucher.pointsCost)} poin',
                    style: _text(12, FontWeight.w700),
                  ),
                ),
                Material(
                  color: active
                      ? GreenLoopColors.green700
                      : GreenLoopColors.cardBorder,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: enabled ? onRedeem : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      child: loading
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              'Tukar',
                              style: _text(11, FontWeight.w600,
                                  color: active
                                      ? Colors.white
                                      : GreenLoopColors.textMuted,
                                  height: 1.4),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Voucher Saya
// ---------------------------------------------------------------------------

void _copyCode(BuildContext context, String code) {
  Clipboard.setData(ClipboardData(text: code));
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(content: Text('Kode $code disalin')),
  );
}

String _voucherLabel(String title, String valueLabel) =>
    title.isNotEmpty ? title : valueLabel;

class _OwnedVoucherCard extends StatelessWidget {
  const _OwnedVoucherCard({required this.voucher});

  final OwnedRewardVoucher voucher;

  @override
  Widget build(BuildContext context) {
    final expiresAt = voucher.expiresAt;
    final (status, tone) = voucher.available
        ? ('Aktif', GLTone.green)
        : voucher.isUsed
        ? ('Terpakai', GLTone.neutral)
        : ('Kedaluwarsa', GLTone.red);
    final note = voucher.available
        ? 'Pakai di checkout'
        : voucher.isUsed
        ? 'Sudah dipakai'
        : 'Sudah tidak berlaku';
    return Opacity(
      opacity: voucher.available ? 1 : 0.6,
      child: GLDashedBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _voucherLabel(voucher.title, voucher.valueLabel),
                    style: _text(13, FontWeight.w700,
                        color: GreenLoopColors.green700),
                  ),
                ),
                GLStatusBadge(label: status, tone: tone, fontSize: 11),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: const BorderSide(color: GreenLoopColors.cardBorder),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: voucher.available
                        ? () => _copyCode(context, voucher.code)
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(voucher.code,
                              style: _text(12, FontWeight.w600, height: 1.3)),
                          if (voucher.available) ...[
                            const SizedBox(width: 8),
                            const Icon(LucideIcons.copy,
                                size: 13, color: GreenLoopColors.green700),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    expiresAt == null || !voucher.available
                        ? note
                        : '$note · s.d. '
                              '${formatShortDate(expiresAt, withYear: true)}',
                    style: _text(10, FontWeight.w400,
                        color: GreenLoopColors.textMuted, height: 1.3),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Riwayat poin
// ---------------------------------------------------------------------------

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.entries});

  final List<RewardTransaction> entries;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GreenLoopColors.cardBorder),
      ),
      child: Column(
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0)
              const Divider(
                  height: 1, thickness: 1, color: GreenLoopColors.cardBorder),
            _HistoryRow(entry: entries[i]),
          ],
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry});

  final RewardTransaction entry;

  @override
  Widget build(BuildContext context) {
    final gained = entry.isCredit;
    final date = entry.createdAt;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.description, style: _text(12, FontWeight.w600)),
                if (date != null) ...[
                  const SizedBox(height: 2),
                  Text(formatShortDate(date),
                      style: _text(10, FontWeight.w400,
                          color: GreenLoopColors.textMuted)),
                ],
              ],
            ),
          ),
          Text(
            gained
                ? '+${formatThousands(entry.pointsDelta)}'
                : '−${formatThousands(-entry.pointsDelta)}',
            style: _text(14, FontWeight.w700,
                color: gained ? GreenLoopColors.green500 : GreenLoopColors.red),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// M24 · Tukar Voucher Berhasil
// ---------------------------------------------------------------------------

/// Bottom sheet setelah voucher berhasil ditukar. Mengembalikan `true` kalau
/// mitra memilih "Pakai di Katalog".
class VoucherRedeemedSheet extends StatelessWidget {
  const VoucherRedeemedSheet({
    required this.voucher,
    required this.owned,
    required this.remainingPoints,
    super.key,
  });

  final RewardVoucherOffer voucher;
  final OwnedRewardVoucher owned;
  final int remainingPoints;

  @override
  Widget build(BuildContext context) {
    final expiresAt = owned.expiresAt;
    final pointsSpent =
        owned.pointsSpent > 0 ? owned.pointsSpent : voucher.pointsCost;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 34),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: GreenLoopColors.cardBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: GreenLoopColors.lime,
                  shape: BoxShape.circle,
                ),
                child: const Icon(LucideIcons.check,
                    size: 36, color: GreenLoopColors.green900),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Voucher Berhasil Ditukar!',
              textAlign: TextAlign.center,
              style: _text(20, FontWeight.w700,
                  color: GreenLoopColors.green900, height: 1.3),
            ),
            const SizedBox(height: 14),
            Text(
              'Voucher sudah masuk ke akunmu dan bisa dipakai saat checkout.',
              textAlign: TextAlign.center,
              style: _text(12, FontWeight.w400,
                  color: GreenLoopColors.textMuted, height: 1.45),
            ),
            const SizedBox(height: 14),
            GLDashedBox(
              color: GreenLoopColors.green100,
              borderColor: GreenLoopColors.green700,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _voucherLabel(voucher.title, voucher.valueLabel),
                          style: _text(15, FontWeight.w700,
                              color: GreenLoopColors.green900),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '−${formatThousands(pointsSpent)} poin',
                          style: _text(11, FontWeight.w600,
                              color: GreenLoopColors.green700, height: 1.2),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            owned.code,
                            key: const Key('redeemed-code'),
                            style: _text(16, FontWeight.w700, height: 1.3),
                          ),
                        ),
                        InkWell(
                          onTap: () => _copyCode(context, owned.code),
                          child: Row(
                            children: [
                              const Icon(LucideIcons.copy,
                                  size: 14, color: GreenLoopColors.green700),
                              const SizedBox(width: 4),
                              Text('Salin',
                                  style: _text(12, FontWeight.w600,
                                      color: GreenLoopColors.green700)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    [
                      if (expiresAt != null)
                        'Berlaku s.d. '
                            '${formatShortDate(expiresAt, withYear: true)}',
                      'Sisa saldo ${formatThousands(remainingPoints)} poin',
                    ].join(' · '),
                    style: _text(11, FontWeight.w400,
                        color: GreenLoopColors.green700),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GreenLoopButton(
              label: 'Pakai di Katalog',
              onPressed: () => Navigator.of(context).pop(true),
            ),
            const SizedBox(height: 14),
            GreenLoopButton(
              label: 'Tutup',
              secondary: true,
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
      ),
    );
  }
}
