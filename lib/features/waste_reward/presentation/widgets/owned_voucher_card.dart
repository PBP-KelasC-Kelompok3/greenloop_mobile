import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/widgets/gl_components.dart';
import '../../../../shared/theme/greenloop_theme.dart';
import '../../data/reward_service.dart';
import 'reward_common.dart';

class OwnedVoucherCard extends StatelessWidget {
  const OwnedVoucherCard({super.key, required this.voucher});

  final OwnedRewardVoucher voucher;

  @override
  Widget build(BuildContext context) {
    final expiresAt = voucher.expiresAt;
    final (status, tone) = voucher.pending
        ? ('Memproses...', GLTone.amber)
        : voucher.available
        ? ('Aktif', GLTone.green)
        : voucher.isUsed
        ? ('Terpakai', GLTone.neutral)
        : ('Kedaluwarsa', GLTone.red);
    final note = voucher.pending
        ? 'Menunggu kode dari server'
        : voucher.available
        ? 'Pakai di checkout'
        : voucher.isUsed
        ? 'Sudah dipakai'
        : 'Sudah tidak berlaku';
    return Opacity(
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
                Material(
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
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
                              style: rewardText(
                                12,
                                FontWeight.w600,
                                height: 1.3,
                              ),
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
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    expiresAt == null || !voucher.available
                        ? note
                        : '$note · s.d. '
                              '${formatShortDate(expiresAt, withYear: true)}',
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
