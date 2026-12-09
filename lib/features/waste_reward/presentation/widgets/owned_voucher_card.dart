import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/widgets/gl_components.dart';
import '../../../../core/widgets/greenloop_widgets.dart';
import '../../../../shared/dummy/dummy_data.dart' show formatThousands;
import '../../../../shared/theme/greenloop_theme.dart';
import '../../data/reward_service.dart';
import 'reward_common.dart';

(String, GLTone) _status(OwnedRewardVoucher voucher) => voucher.pending
    ? ('Memproses...', GLTone.amber)
    : voucher.available
    ? ('Aktif', GLTone.green)
    : voucher.isUsed
    ? ('Terpakai', GLTone.neutral)
    : ('Kedaluwarsa', GLTone.red);

/// Kartu "Voucher Saya" yang bisa dibalik seperti kartu di dompet.
///
/// Gestur: tap membalik kartu (sisi belakang menampilkan kode besar plus
/// tombol Salin dan Detail), geser ke kiri membuka detail, tahan lama
/// menyalin kode (dengan getar ringan), ikon salin juga menyalin kode.
///
/// [onOpenDetail] dipakai tata letak lebar (tablet) untuk menampilkan detail
/// di panel samping; bila null, detail dibuka sebagai bottom sheet.
class OwnedVoucherCard extends StatefulWidget {
  const OwnedVoucherCard({
    required this.voucher,
    this.onOpenDetail,
    this.selected = false,
    super.key,
  });

  final OwnedRewardVoucher voucher;
  final ValueChanged<OwnedRewardVoucher>? onOpenDetail;

  /// true bila detail voucher ini sedang tampil di panel samping.
  final bool selected;

  static const flipDuration = Duration(milliseconds: 420);

  @override
  State<OwnedVoucherCard> createState() => _OwnedVoucherCardState();
}

class _OwnedVoucherCardState extends State<OwnedVoucherCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flip = AnimationController(
    vsync: this,
    duration: OwnedVoucherCard.flipDuration,
  );

  OwnedRewardVoucher get voucher => widget.voucher;
  bool get _showingBack => _flip.value >= 0.5;

  @override
  void didUpdateWidget(OwnedVoucherCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Voucher yang sedang diproses tidak punya sisi belakang.
    if (voucher.pending && _flip.value != 0) _flip.value = 0;
  }

  @override
  void dispose() {
    _flip.dispose();
    super.dispose();
  }

  void _toggle() {
    if (voucher.pending) return;
    final toBack =
        _flip.status != AnimationStatus.forward &&
        _flip.status != AnimationStatus.completed;
    if (MediaQuery.disableAnimationsOf(context)) {
      _flip.value = toBack ? 1 : 0;
    } else if (toBack) {
      _flip.forward();
    } else {
      _flip.reverse();
    }
  }

  void _openDetail() {
    if (voucher.pending) return;
    if (widget.onOpenDetail case final open?) {
      open(voucher);
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x8008140D),
      builder: (_) => VoucherDetailSheet(voucher: voucher),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (status, _) = _status(voucher);
    final label = voucherDisplayLabel(voucher.title, voucher.valueLabel);
    return Semantics(
      container: true,
      button: !voucher.pending,
      selected: widget.selected,
      label:
          'Voucher $label, $status'
          '${voucher.available ? ', kode ${voucher.code}' : ''}',
      hint: voucher.pending
          ? null
          : _showingBack
          ? 'Ketuk untuk membalik kembali'
          : 'Ketuk untuk membalik kartu',
      onLongPressHint: voucher.available ? 'Salin kode' : null,
      child: GestureDetector(
        key: ValueKey('owned-voucher-${voucher.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: _toggle,
        onLongPress: voucher.available
            ? () => copyVoucherCode(context, voucher.code)
            : null,
        onHorizontalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) < -250) _openDetail();
        },
        child: AnimatedBuilder(
          animation: _flip,
          builder: (context, _) {
            final t = Curves.easeInOut.transform(_flip.value);
            final back = t >= 0.5;
            // Sisi belakang diputar setengah lingkaran lagi supaya tidak
            // terbaca terbalik (mirror).
            final angle = math.pi * t + (back ? math.pi : 0);
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0012)
                ..rotateY(angle),
              // Sisi depan selalu menentukan ukuran supaya tinggi kartu
              // tidak melompat saat dibalik.
              child: Stack(
                children: [
                  Visibility(
                    visible: !back,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: _OwnedVoucherFront(
                      voucher: voucher,
                      selected: widget.selected,
                    ),
                  ),
                  if (back)
                    Positioned.fill(
                      child: _OwnedVoucherBack(
                        voucher: voucher,
                        onDetail: _openDetail,
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _OwnedVoucherFront extends StatelessWidget {
  const _OwnedVoucherFront({required this.voucher, required this.selected});

  final OwnedRewardVoucher voucher;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final expiresAt = voucher.expiresAt;
    final (status, tone) = _status(voucher);
    final note = voucher.pending
        ? 'Menunggu kode dari server'
        : voucher.available
        ? 'Ketuk untuk balik · tahan untuk salin'
        : voucher.isUsed
        ? 'Sudah dipakai'
        : 'Sudah tidak berlaku';
    return Opacity(
      opacity: voucher.available || voucher.pending ? 1 : 0.6,
      child: GLDashedBox(
        color: selected ? GreenLoopColors.green100 : GreenLoopColors.green50,
        borderColor: selected
            ? GreenLoopColors.green900
            : GreenLoopColors.green500,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    voucherDisplayLabel(voucher.title, voucher.valueLabel),
                    style: rewardText(
                      13,
                      FontWeight.w700,
                      color: GreenLoopColors.green700,
                    ),
                  ),
                ),
                GLStatusBadge(label: status, tone: tone, fontSize: 11),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _CodeChip(voucher: voucher),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    expiresAt == null || !voucher.available
                        ? note
                        : 's.d. ${formatShortDate(expiresAt, withYear: true)}'
                              ' · $note',
                    style: rewardText(
                      10,
                      FontWeight.w400,
                      color: GreenLoopColors.textMuted,
                      height: 1.3,
                    ),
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

/// Sisi belakang kartu: kode besar untuk dibacakan/diketik di kasir.
class _OwnedVoucherBack extends StatelessWidget {
  const _OwnedVoucherBack({required this.voucher, required this.onDetail});

  final OwnedRewardVoucher voucher;
  final VoidCallback onDetail;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('owned-voucher-back-${voucher.id}'),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: voucher.available
            ? GreenLoopColors.green900
            : GreenLoopColors.textMuted,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  voucher.available ? 'Kode voucher' : 'Voucher tidak aktif',
                  style: rewardText(10, FontWeight.w500, color: Colors.white70),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    voucher.code,
                    style: rewardText(
                      18,
                      FontWeight.w700,
                      color: Colors.white,
                    ).copyWith(letterSpacing: 1.5),
                  ),
                ),
              ],
            ),
          ),
          if (voucher.available)
            IconButton(
              key: ValueKey('owned-voucher-copy-${voucher.id}'),
              tooltip: 'Salin kode',
              visualDensity: VisualDensity.compact,
              onPressed: () => copyVoucherCode(context, voucher.code),
              icon: const Icon(LucideIcons.copy, size: 18, color: Colors.white),
            ),
          IconButton(
            key: ValueKey('owned-voucher-detail-${voucher.id}'),
            tooltip: 'Lihat detail',
            visualDensity: VisualDensity.compact,
            onPressed: onDetail,
            icon: const Icon(
              LucideIcons.chevronRight,
              size: 20,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

/// Animasi masuk satu kali (geser + pudar) untuk voucher yang baru muncul.
/// Dilewati bila pengguna mematikan animasi di pengaturan aksesibilitas.
class RewardEntrance extends StatefulWidget {
  const RewardEntrance({required this.child, super.key});

  final Widget child;

  static const duration = Duration(milliseconds: 380);

  @override
  State<RewardEntrance> createState() => _RewardEntranceState();
}

class _RewardEntranceState extends State<RewardEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: RewardEntrance.duration,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isAnimating || _controller.isCompleted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizeTransition(
      sizeFactor: _curve,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: _curve,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, -0.25),
            end: Offset.zero,
          ).animate(_curve),
          child: widget.child,
        ),
      ),
    );
  }
}

class _CodeChip extends StatelessWidget {
  const _CodeChip({required this.voucher});

  final OwnedRewardVoucher voucher;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: GreenLoopColors.cardBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: voucher.available
            ? () => copyVoucherCode(context, voucher.code)
            : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (voucher.pending)
                const SizedBox(
                  key: Key('owned-voucher-pending'),
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: GreenLoopColors.green700,
                  ),
                )
              else
                Text(
                  voucher.code,
                  style: rewardText(12, FontWeight.w600, height: 1.3),
                ),
              if (voucher.available) ...[
                const SizedBox(width: 8),
                const Icon(
                  LucideIcons.copy,
                  size: 13,
                  color: GreenLoopColors.green700,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Detail satu voucher milik Mitra.
///
/// Tampil sebagai bottom sheet di HP. Bila [onClose] diisi, tampil sebagai
/// panel samping (tata letak tablet) tanpa menutup rute apa pun.
class VoucherDetailSheet extends StatelessWidget {
  const VoucherDetailSheet({required this.voucher, this.onClose, super.key});

  final OwnedRewardVoucher voucher;
  final VoidCallback? onClose;

  bool get _embedded => onClose != null;

  void _close(BuildContext context) =>
      _embedded ? onClose!() : Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final (status, tone) = _status(voucher);
    String date(DateTime? value) =>
        value == null ? '-' : formatShortDate(value, withYear: true);
    final rows = <(String, String)>[
      ('Nilai', voucher.valueLabel),
      ('Poin ditukar', '${formatThousands(voucher.pointsSpent)} poin'),
      ('Ditukar', date(voucher.acquiredAt)),
      ('Berlaku s.d.', date(voucher.expiresAt)),
      if (voucher.usedAt != null) ('Dipakai', date(voucher.usedAt)),
    ];
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_embedded) ...[
          const RewardSheetHandle(),
          const SizedBox(height: 14),
        ],
        Row(
          children: [
            Expanded(
              child: Text(
                voucherDisplayLabel(voucher.title, voucher.valueLabel),
                style: rewardText(
                  18,
                  FontWeight.w700,
                  color: GreenLoopColors.green900,
                  height: 1.3,
                ),
              ),
            ),
            GLStatusBadge(label: status, tone: tone, fontSize: 11),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: GreenLoopColors.green100,
            borderRadius: BorderRadius.circular(12),
          ),
          child: SelectableText(
            voucher.code,
            textAlign: TextAlign.center,
            style: rewardText(
              20,
              FontWeight.w700,
              color: GreenLoopColors.green900,
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final (label, value) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: rewardText(
                      12,
                      FontWeight.w500,
                      color: GreenLoopColors.textMuted,
                    ),
                  ),
                ),
                Text(value, style: rewardText(12, FontWeight.w600)),
              ],
            ),
          ),
        if (voucherUsageNote(
              kind: voucher.kind,
              minimumSubtotal: voucher.minimumSubtotal,
            )
            case final note?) ...[
          const SizedBox(height: 8),
          Text(
            note,
            style: rewardText(
              11,
              FontWeight.w500,
              color: GreenLoopColors.green700,
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (voucher.available)
          GreenLoopButton(
            label: 'Salin Kode',
            icon: LucideIcons.copy,
            onPressed: () {
              copyVoucherCode(context, voucher.code);
              if (!_embedded) Navigator.of(context).pop();
            },
          ),
        if (voucher.available) const SizedBox(height: 10),
        GreenLoopButton(
          label: 'Tutup',
          secondary: true,
          onPressed: () => _close(context),
        ),
      ],
    );
    if (_embedded) {
      return Semantics(
        container: true,
        liveRegion: true,
        label: 'Detail voucher',
        child: Container(
          key: const Key('voucher-detail-panel'),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: GreenLoopColors.cardBorder),
          ),
          child: content,
        ),
      );
    }
    return Container(
      key: const Key('voucher-detail-sheet'),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
      child: SafeArea(top: false, child: SingleChildScrollView(child: content)),
    );
  }
}
