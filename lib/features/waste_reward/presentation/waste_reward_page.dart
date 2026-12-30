import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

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
import 'widgets/reward_search_field.dart';
import 'widgets/reward_visuals.dart';
import 'widgets/tier_benefits_card.dart';
import 'widgets/voucher_check_sheet.dart';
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

  /// Voucher yang detailnya tampil di panel samping (hanya tata letak lebar).
  int? _selectedVoucherId;
  final _detailPanelKey = GlobalKey();

  void _selectVoucher(OwnedRewardVoucher voucher) {
    setState(() => _selectedVoucherId = voucher.id);
    // Panel ada di atas kolom kanan; gulir supaya terlihat bila tertutup.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final panel = _detailPanelKey.currentContext;
      if (panel == null || !panel.mounted) return;
      Scrollable.ensureVisible(
        panel,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 250),
      );
    });
  }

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
              // Transisi halus antara skeleton, error, dan data.
              child: AnimatedSwitcher(
                duration: rewardMotion(
                  context,
                  const Duration(milliseconds: 300),
                ),
                switchInCurve: Curves.easeOut,
                child: summary != null
                    ? RefreshIndicator(
                        key: const ValueKey('reward-content'),
                        color: GreenLoopColors.green700,
                        onRefresh: _refresh,
                        child: _buildContent(summary),
                      )
                    : _controller.status == RewardStatus.error
                    ? RewardLoadError(
                        key: const ValueKey('reward-error-state'),
                        message:
                            _controller.error ??
                            'Data reward belum bisa dimuat.',
                        onRetry: _controller.load,
                      )
                    : const RewardSkeleton(key: Key('reward-loading')),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Muat halaman riwayat berikutnya saat daftar hampir mentok bawah.
  bool _onScroll(ScrollNotification notification) {
    if (_showAllHistory &&
        notification.metrics.axis == Axis.vertical &&
        notification.metrics.extentAfter < 240) {
      _controller.loadMoreHistory();
    }
    return false;
  }

  /// Lebar minimal untuk tata letak dua kolom (tablet / landscape).
  static const wideBreakpoint = 600.0;

  Widget _buildContent(RewardSummary summary) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= wideBreakpoint;
        final top = <Widget>[
          if (_controller.cachedAt case final savedAt?) ...[
            RewardOfflineBanner(
              savedAt: savedAt,
              offline: _controller.isOffline,
            ),
            const SizedBox(height: 12),
          ],
          RewardPointsCard(
            balance: summary.balance,
            lifetimePoints: summary.lifetimePoints,
            membership: summary.membership,
          ),
          if (summary.tierBenefits.isNotEmpty) ...[
            const SizedBox(height: 12),
            TierBenefitsCard(
              benefits: summary.tierBenefits,
              currentTier: summary.membership.tier,
            ),
          ],
          const SizedBox(height: 12),
          RewardSearchField(onChanged: _controller.setQuery),
          const SizedBox(height: 12),
        ];
        final List<Widget> children;
        if (wide) {
          // Kiri: saldo, katalog (grid), voucher saya. Kanan: riwayat poin.
          children = [
            Center(
              child: ConstrainedBox(
                key: const Key('reward-wide-layout'),
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ...top,
                          ..._catalogSection(summary, grid: true),
                          const SizedBox(height: 16),
                          ..._ownedSection(summary, wide: true),
                        ],
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ..._detailPanel(summary),
                          ..._historySection(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ];
        } else {
          children = [
            ...top,
            ..._catalogSection(summary),
            const SizedBox(height: 12),
            ..._ownedSection(summary),
            const SizedBox(height: 4),
            ..._historySection(),
          ];
        }
        return NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: ListView(
            key: const Key('reward-scroll'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(wide ? 24 : 20, 0, wide ? 24 : 20, 16),
            children: children,
          ),
        );
      },
    );
  }

  static const _voucherKinds = <(String, String?)>[
    ('Semua', null),
    ('Diskon', 'discount'),
    ('Ongkir', 'shipping'),
    ('Grosir', 'wholesale'),
  ];

  static const _historyKinds = <(String, String?)>[
    ('Semua', null),
    ('Setoran', 'pickup'),
    ('Penukaran', 'redemption'),
  ];

  Widget _chips(
    List<(String, String?)> options,
    String? selected,
    ValueChanged<String?> onSelected, {
    required Key key,
  }) => GLFilterChips(
    key: key,
    labels: [for (final (label, _) in options) label],
    selectedIndex: options.indexWhere((option) => option.$2 == selected),
    onSelected: (index) => onSelected(options[index].$2),
    padding: EdgeInsets.zero,
    dense: true,
  );

  Widget _offerCard(RewardVoucherOffer voucher, {double? width}) =>
      VoucherOfferCard(
        voucher: voucher,
        width: width,
        enabled: _controller.canRedeem(voucher),
        loading: _controller.redeemingId == voucher.id,
        onRedeem: () => _redeem(voucher),
      );

  /// Katalog voucher: geser horizontal di HP, grid di layar lebar.
  List<Widget> _catalogSection(RewardSummary summary, {bool grid = false}) {
    final vouchers = _controller.filteredVouchers;
    // Masa berlaku diatur admin per voucher, jadi teksnya ikut data server.
    final validity = voucherValidityLabel(
      summary.vouchers.map((voucher) => voucher.validDays),
    );
    return [
      RewardSectionTitle(
        title: 'Tukar Poin jadi Voucher',
        trailing: validity == null
            ? null
            : Text(
                validity,
                key: const Key('voucher-validity'),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: GreenLoopColors.textMuted,
                ),
              ),
      ),
      const SizedBox(height: 10),
      if (summary.vouchers.isNotEmpty) ...[
        _chips(
          _voucherKinds,
          _controller.voucherKind,
          _controller.setVoucherKind,
          key: const Key('voucher-kind-chips'),
        ),
        const SizedBox(height: 12),
      ],
      if (summary.vouchers.isEmpty)
        const RewardEmptyNote('Belum ada voucher yang bisa ditukar saat ini.')
      else if (vouchers.isEmpty)
        const RewardEmptyNote('Tidak ada voucher yang cocok dengan filter.')
      else if (grid)
        LayoutBuilder(
          key: const Key('voucher-grid'),
          builder: (context, constraints) {
            const gap = 12.0;
            final columns = (constraints.maxWidth / 190).floor().clamp(2, 4);
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final voucher in vouchers)
                  _offerCard(voucher, width: width),
              ],
            );
          },
        )
      else
        SingleChildScrollView(
          key: const Key('voucher-catalog'),
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, voucher) in vouchers.indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  _offerCard(voucher),
                ],
              ],
            ),
          ),
        ),
    ];
  }

  /// Panel detail voucher di kolom kanan (master-detail tablet).
  List<Widget> _detailPanel(RewardSummary summary) {
    final id = _selectedVoucherId;
    if (id == null) return const [];
    final voucher = summary.ownedVouchers
        .where((v) => v.id == id && !v.pending)
        .firstOrNull;
    if (voucher == null) return const [];
    return [
      AnimatedSwitcher(
        key: _detailPanelKey,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        child: VoucherDetailSheet(
          key: ValueKey('voucher-detail-${voucher.id}'),
          voucher: voucher,
          onClose: () => setState(() => _selectedVoucherId = null),
        ),
      ),
      const SizedBox(height: 16),
    ];
  }

  List<Widget> _ownedSection(RewardSummary summary, {bool wide = false}) {
    final owned = _controller.filteredOwnedVouchers;
    // Tata letak lebar: detail tampil di panel kanan, bukan bottom sheet.
    Widget card(OwnedRewardVoucher voucher) => OwnedVoucherCard(
      voucher: voucher,
      selected: wide && voucher.id == _selectedVoucherId,
      onOpenDetail: wide ? _selectVoucher : null,
    );
    return [
      RewardSectionTitle(
        title: 'Voucher Saya',
        trailing: TextButton.icon(
          key: const Key('open-voucher-check'),
          onPressed: () => _sheet<void>(
            VoucherCheckSheet(onCheck: _controller.checkVoucherCode),
          ),
          icon: const Icon(
            LucideIcons.scanSearch,
            size: 16,
            color: GreenLoopColors.green700,
          ),
          label: const Text(
            'Cek kode',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: GreenLoopColors.green700,
            ),
          ),
        ),
      ),
      const SizedBox(height: 8),
      if (summary.ownedVouchers.isEmpty)
        const RewardEmptyNote(
          'Belum ada voucher. Tukar Waste Points-mu di atas untuk '
          'mendapatkan potongan belanja.',
        )
      else if (owned.isEmpty)
        const RewardEmptyNote('Tidak ada voucher milikmu yang cocok.')
      else
        for (final voucher in owned)
          // Voucher baru ("Memproses...") masuk dengan animasi; begitu kode
          // dari server tiba, kartunya menggantikan tempat yang sama.
          if (voucher.pending)
            RewardEntrance(
              key: ValueKey('owned-entrance-${voucher.id}'),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: card(voucher),
              ),
            )
          else
            Padding(
              key: ValueKey('owned-slot-${voucher.id}'),
              padding: const EdgeInsets.only(bottom: 8),
              child: card(voucher),
            ),
    ];
  }

  List<Widget> _historySection() {
    final all = _controller.filteredHistory;
    final filtered =
        _controller.query.isNotEmpty || _controller.historyKind != null;
    final entries = _showAllHistory ? all : all.take(2).toList();
    final expandable = all.length > 2 || _controller.hasMoreHistory;
    return [
      RewardSectionTitle(
        title: 'Riwayat Poin',
        trailing: expandable
            ? GestureDetector(
                onTap: () => setState(() => _showAllHistory = !_showAllHistory),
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
      const SizedBox(height: 10),
      _chips(
        _historyKinds,
        _controller.historyKind,
        _controller.setHistoryKind,
        key: const Key('history-kind-chips'),
      ),
      const SizedBox(height: 12),
      if (entries.isEmpty && !_controller.isLoadingHistory)
        RewardEmptyNote(
          filtered
              ? 'Tidak ada riwayat yang cocok dengan filter.'
              : 'Belum ada riwayat poin. Poin masuk setelah setoran limbahmu '
                    'terverifikasi dan ditimbang kurir.',
        )
      else if (entries.isNotEmpty)
        RewardHistoryCard(entries: entries),
      if (_showAllHistory || entries.isEmpty)
        RewardHistoryFooter(
          loading: _controller.isLoadingHistory,
          error: _controller.historyError,
          hasMore: _controller.hasMoreHistory,
          shown: all.length,
          total: _controller.historyCount,
          onLoadMore: _controller.loadMoreHistory,
        ),
    ];
  }
}
