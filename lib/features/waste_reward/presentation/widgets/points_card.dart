import 'package:flutter/material.dart';

import '../../../../core/widgets/gl_components.dart';
import '../../../../shared/dummy/dummy_data.dart' show formatThousands;
import '../../../../shared/theme/greenloop_theme.dart';
import '../../data/reward_service.dart';
import 'reward_common.dart';
import 'reward_visuals.dart';

class RewardPointsCard extends StatelessWidget {
  const RewardPointsCard({
    super.key,
    required this.balance,
    required this.lifetimePoints,
    required this.membership,
  });

  final int balance;

  /// Total poin yang pernah didapat; dasar level, tidak berkurang saat tukar.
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
                          style: rewardText(
                            13,
                            FontWeight.w400,
                            color: Colors.white,
                          ),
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
                    children: [
                      Expanded(
                        // Saldo besar atau font sistem besar: perkecil,
                        // jangan meluber.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              AnimatedPoints(
                                key: const Key('points-balance'),
                                value: balance,
                                style: rewardText(
                                  32,
                                  FontWeight.w700,
                                  color: GreenLoopColors.lime,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'poin',
                                style: rewardText(
                                  14,
                                  FontWeight.w500,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      LevelProgressRing(
                        key: const Key('level-ring'),
                        progress: membership.progress,
                        size: 56,
                      ),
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
                          style: rewardText(
                            12,
                            FontWeight.w400,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Total poin kumulatif (dasar level): satu baris,
                      // mengecil bila layar sempit atau font sistem besar.
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            '${formatThousands(lifetimePoints)} / '
                            '${formatThousands(membership.nextThreshold)} '
                            'terkumpul',
                            key: const Key('lifetime-points'),
                            maxLines: 1,
                            style: rewardText(
                              12,
                              FontWeight.w600,
                              color: GreenLoopColors.lime,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: membership.progress / 100),
                    duration: rewardMotion(context, rewardValueAnimation),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => GLProgressBar(value: value),
                  ),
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
                                ? rewardText(
                                    10,
                                    FontWeight.w600,
                                    color: GreenLoopColors.lime,
                                  )
                                : rewardText(
                                    10,
                                    FontWeight.w400,
                                    color: Colors.white,
                                  ),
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
