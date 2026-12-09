import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/widgets/gl_components.dart';
import '../../../../core/widgets/greenloop_widgets.dart';
import '../../../../shared/dummy/dummy_data.dart' show formatThousands;
import '../../../../shared/theme/greenloop_theme.dart';
import '../../data/reward_service.dart';
import 'reward_common.dart';
import 'reward_visuals.dart';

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
    final pointsSpent = owned.pointsSpent > 0
        ? owned.pointsSpent
        : voucher.pointsCost;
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
            const RewardSheetHandle(),
            const SizedBox(height: 14),
            // Centang "meletup" masuk saat sheet muncul.
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: rewardMotion(
                context,
                const Duration(milliseconds: 650),
              ),
              curve: Curves.elasticOut,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Center(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: const BoxDecoration(
                    color: GreenLoopColors.lime,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    LucideIcons.check,
                    size: 36,
                    color: GreenLoopColors.green900,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Voucher Berhasil Ditukar!',
              textAlign: TextAlign.center,
              style: rewardText(
                20,
                FontWeight.w700,
                color: GreenLoopColors.green900,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Voucher sudah masuk ke akunmu dan bisa dipakai saat checkout.',
              textAlign: TextAlign.center,
              style: rewardText(
                12,
                FontWeight.w400,
                color: GreenLoopColors.textMuted,
                height: 1.45,
              ),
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
                          voucherDisplayLabel(
                            voucher.title,
                            voucher.valueLabel,
                          ),
                          style: rewardText(
                            15,
                            FontWeight.w700,
                            color: GreenLoopColors.green900,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '−${formatThousands(pointsSpent)} poin',
                          style: rewardText(
                            11,
                            FontWeight.w600,
                            color: GreenLoopColors.green700,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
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
                            style: rewardText(16, FontWeight.w700, height: 1.3),
                          ),
                        ),
                        InkWell(
                          onTap: () => copyVoucherCode(context, owned.code),
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.copy,
                                size: 14,
                                color: GreenLoopColors.green700,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Salin',
                                style: rewardText(
                                  12,
                                  FontWeight.w600,
                                  color: GreenLoopColors.green700,
                                ),
                              ),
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
                    style: rewardText(
                      11,
                      FontWeight.w400,
                      color: GreenLoopColors.green700,
                    ),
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
