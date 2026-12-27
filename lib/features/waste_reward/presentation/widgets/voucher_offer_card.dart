import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../shared/dummy/dummy_data.dart' show formatThousands;
import '../../../../shared/theme/greenloop_theme.dart';
import '../../data/reward_service.dart';
import 'reward_common.dart';
import 'reward_visuals.dart';

/// Tinggi bagian bawah tiket (harga + tombol Tukar).
const _footerHeight = 48.0;

class VoucherOfferCard extends StatelessWidget {
  const VoucherOfferCard({
    super.key,
    required this.voucher,
    required this.enabled,
    required this.loading,
    required this.onRedeem,
    this.width,
  });

  /// Lebar kartu; default 170 untuk katalog geser di HP.
  final double? width;

  final RewardVoucherOffer voucher;
  final bool enabled;
  final bool loading;
  final VoidCallback onRedeem;

  @override
  Widget build(BuildContext context) {
    final premium = voucher.isWholesale;
    final accent = premium ? GreenLoopColors.lime : GreenLoopColors.green700;
    final active = enabled || loading;
    return Semantics(
      container: true,
      child: Container(
        width: width ?? 170,
        // Bentuk tiket (digambar sendiri): potongan setengah lingkaran di
        // batas bagian atas dan tombol tukar.
        // Warna bagian atas mengisi seluruh kartu, jadi kartu yang ditinggikan
        // mengikuti tetangganya tidak punya celah di atas garis putus-putus.
        decoration: ShapeDecoration(
          color: premium ? GreenLoopColors.green900 : GreenLoopColors.green100,
          shape: const TicketShapeBorder(notchFromBottom: _footerHeight),
        ),
        // Garis tepi di depan supaya tidak tertutup bagian bawah yang putih.
        foregroundDecoration: const ShapeDecoration(
          shape: TicketShapeBorder(
            notchFromBottom: _footerHeight,
            side: BorderSide(color: GreenLoopColors.cardBorder),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Padding(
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
                          style: rewardText(10, FontWeight.w500, color: accent),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    voucher.valueLabel,
                    style: rewardText(
                      17,
                      FontWeight.w700,
                      color: premium
                          ? GreenLoopColors.lime
                          : GreenLoopColors.green900,
                      height: 1.3,
                    ),
                  ),
                  if (voucher.tierLabel case final tierLabel?) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          voucher.tierLocked
                              ? LucideIcons.lock
                              : LucideIcons.star,
                          size: 11,
                          color: accent,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            tierLabel,
                            overflow: TextOverflow.ellipsis,
                            style: rewardText(
                              10,
                              FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (voucher.description.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      voucher.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: rewardText(
                        10,
                        FontWeight.w400,
                        color: premium
                            ? Colors.white
                            : GreenLoopColors.textMuted,
                        height: 1.3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            ColoredBox(
              color: Colors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const DashedDivider(),
                  Container(
                    height: _footerHeight,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.center,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${formatThousands(voucher.pointsCost)} poin',
                            style: rewardText(12, FontWeight.w700),
                          ),
                        ),
                        Semantics(
                          button: true,
                          enabled: enabled,
                          label: loading
                              ? 'Sedang menukar ${voucher.valueLabel}'
                              : voucher.tierLocked
                              ? '${voucher.valueLabel} terkunci, terbuka di level '
                                    '${voucher.minTier}'
                              : 'Tukar ${voucher.valueLabel} seharga '
                                    '${formatThousands(voucher.pointsCost)} poin',
                          excludeSemantics: true,
                          child: Material(
                            color: active
                                ? GreenLoopColors.green700
                                : GreenLoopColors.cardBorder,
                            borderRadius: BorderRadius.circular(8),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: enabled ? onRedeem : null,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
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
                                        voucher.tierLocked
                                            ? 'Terkunci'
                                            : 'Tukar',
                                        style: rewardText(
                                          11,
                                          FontWeight.w600,
                                          color: active
                                              ? Colors.white
                                              : GreenLoopColors.textMuted,
                                          height: 1.4,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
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
