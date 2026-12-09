import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/widgets/greenloop_widgets.dart';
import '../../../../shared/dummy/dummy_data.dart' show formatThousands;
import '../../../../shared/theme/greenloop_theme.dart';
import '../../data/reward_service.dart';
import 'reward_common.dart';

/// Langkah konfirmasi sebelum menukar poin. Mengembalikan `true` bila Mitra
/// menekan "Tukar Sekarang".
class RedeemConfirmSheet extends StatefulWidget {
  const RedeemConfirmSheet({
    required this.voucher,
    required this.balance,
    super.key,
  });

  final RewardVoucherOffer voucher;
  final int balance;

  @override
  State<RedeemConfirmSheet> createState() => _RedeemConfirmSheetState();
}

class _RedeemConfirmSheetState extends State<RedeemConfirmSheet> {
  /// Tombol hanya bisa ditekan sekali, walau sheet belum selesai menutup.
  bool _confirmed = false;

  void _confirm() {
    if (_confirmed) return;
    setState(() => _confirmed = true);
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final voucher = widget.voucher;
    final remaining = widget.balance - voucher.pointsCost;
    return Container(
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
              Text(
                'Tukar Voucher?',
                style: rewardText(
                  18,
                  FontWeight.w700,
                  color: GreenLoopColors.green900,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Periksa rincian poin sebelum menukar. Poin yang sudah '
                'ditukar tidak bisa dikembalikan.',
                style: rewardText(
                  12,
                  FontWeight.w400,
                  color: GreenLoopColors.textMuted,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: GreenLoopColors.green100,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.ticket,
                      size: 20,
                      color: GreenLoopColors.green700,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            voucher.kindLabel,
                            style: rewardText(
                              11,
                              FontWeight.w500,
                              color: GreenLoopColors.green700,
                            ),
                          ),
                          Text(
                            voucherDisplayLabel(
                              voucher.title,
                              voucher.valueLabel,
                            ),
                            style: rewardText(
                              14,
                              FontWeight.w700,
                              color: GreenLoopColors.green900,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _Line(
                'Saldo sekarang',
                '${formatThousands(widget.balance)} poin',
              ),
              _Line(
                'Biaya voucher',
                '−${formatThousands(voucher.pointsCost)} poin',
                valueColor: GreenLoopColors.red,
              ),
              const Divider(height: 16, color: GreenLoopColors.cardBorder),
              _Line(
                'Sisa saldo',
                '${formatThousands(remaining)} poin',
                bold: true,
                valueKey: const Key('confirm-remaining'),
              ),
              _Line(
                'Masa berlaku',
                '${voucher.validDays} hari setelah ditukar',
              ),
              if (voucherUsageNote(
                    kind: voucher.kind,
                    minimumSubtotal: voucher.minimumSubtotal,
                  )
                  case final note?) ...[
                const SizedBox(height: 8),
                Text(
                  note,
                  key: const Key('voucher-usage-note'),
                  style: rewardText(
                    11,
                    FontWeight.w500,
                    color: GreenLoopColors.green700,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              GreenLoopButton(
                key: const Key('confirm-redeem'),
                label: 'Tukar Sekarang',
                onPressed: _confirmed ? null : _confirm,
              ),
              const SizedBox(height: 10),
              GreenLoopButton(
                label: 'Batal',
                secondary: true,
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(
    this.label,
    this.value, {
    this.bold = false,
    this.valueColor = GreenLoopColors.textInk,
    this.valueKey,
  });

  final String label;
  final String value;
  final bool bold;
  final Color valueColor;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final weight = bold ? FontWeight.w700 : FontWeight.w500;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: rewardText(12, weight, color: GreenLoopColors.textMuted),
            ),
          ),
          Text(
            value,
            key: valueKey,
            style: rewardText(bold ? 14 : 12, weight, color: valueColor),
          ),
        ],
      ),
    );
  }
}
