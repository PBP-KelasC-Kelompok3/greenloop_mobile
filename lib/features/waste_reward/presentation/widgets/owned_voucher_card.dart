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

/// Kartu "Voucher Saya".
///
/// Gestur: tap atau geser ke kiri membuka detail, tahan lama menyalin kode
/// (dengan getar ringan), ikon salin juga menyalin kode.
class OwnedVoucherCard extends StatelessWidget {
  const OwnedVoucherCard({required this.voucher, super.key});

  final OwnedRewardVoucher voucher;

  void _openDetail(BuildContext context) {
    if (voucher.pending) return;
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
    final expiresAt = voucher.expiresAt;
    final (status, tone) = _status(voucher);
    final note = voucher.pending
        ? 'Menunggu kode dari server'
        : voucher.available
        ? 'Tahan untuk salin · geser untuk detail'
        : voucher.isUsed
        ? 'Sudah dipakai'
        : 'Sudah tidak berlaku';
    return GestureDetector(
      key: ValueKey('owned-voucher-${voucher.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _openDetail(context),
      onLongPress: voucher.available
          ? () => copyVoucherCode(context, voucher.code)
          : null,
      onHorizontalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) < -250) _openDetail(context);
      },
      child: Opacity(
        opacity: voucher.available || voucher.pending ? 1 : 0.6,
        child: GLDashedBox(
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
class VoucherDetailSheet extends StatelessWidget {
  const VoucherDetailSheet({required this.voucher, super.key});

  final OwnedRewardVoucher voucher;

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
    return Container(
      key: const Key('voucher-detail-sheet'),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const RewardSheetHandle(),
              const SizedBox(height: 14),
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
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
                    Navigator.of(context).pop();
                  },
                ),
              if (voucher.available) const SizedBox(height: 10),
              GreenLoopButton(
                label: 'Tutup',
                secondary: true,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
