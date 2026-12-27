import 'package:flutter/material.dart';

import '../../../../shared/dummy/dummy_data.dart' show formatThousands;
import '../../../../shared/theme/greenloop_theme.dart';
import '../../data/reward_service.dart';
import 'reward_common.dart';

/// Benefit tiap level: tarif poin per kg dan total poin untuk mencapainya.
class TierBenefitsCard extends StatelessWidget {
  const TierBenefitsCard({
    super.key,
    required this.benefits,
    required this.currentTier,
  });

  final List<RewardTierBenefit> benefits;
  final String currentTier;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('tier-benefits'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GreenLoopColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Benefit Tiap Level',
            style: rewardText(
              14,
              FontWeight.w700,
              color: GreenLoopColors.green900,
            ),
          ),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, benefit) in benefits.indexed) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: _TierTile(
                      benefit: benefit,
                      current: benefit.tier == currentTier,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Naik level juga membuka voucher khusus. Tarif baru berlaku mulai '
            'setoran berikutnya.',
            style: rewardText(
              11,
              FontWeight.w400,
              color: GreenLoopColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _TierTile extends StatelessWidget {
  const _TierTile({required this.benefit, required this.current});

  final RewardTierBenefit benefit;
  final bool current;

  /// Satu baris yang mengecil di layar sempit atau font sistem besar.
  Widget _line(String text, TextStyle style) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(text, maxLines: 1, style: style),
  );

  @override
  Widget build(BuildContext context) {
    final foreground = current ? Colors.white : GreenLoopColors.green900;
    final muted = current ? Colors.white : GreenLoopColors.textMuted;
    return Semantics(
      container: true,
      label:
          'Level ${benefit.tier}, ${benefit.pointsPerKg} poin per kilogram, '
          'mulai ${formatThousands(benefit.threshold)} poin'
          '${current ? ', levelmu sekarang' : ''}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: BoxDecoration(
          color: current ? GreenLoopColors.green700 : GreenLoopColors.green100,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            _line(
              benefit.tier,
              rewardText(11, FontWeight.w600, color: foreground),
            ),
            _line(
              '${benefit.pointsPerKg}',
              rewardText(20, FontWeight.w700, color: foreground, height: 1.3),
            ),
            _line('poin/kg', rewardText(10, FontWeight.w500, color: muted)),
            const SizedBox(height: 4),
            _line(
              current ? 'Levelmu' : '${formatThousands(benefit.threshold)}+',
              rewardText(10, FontWeight.w600, color: muted),
            ),
          ],
        ),
      ),
    );
  }
}
