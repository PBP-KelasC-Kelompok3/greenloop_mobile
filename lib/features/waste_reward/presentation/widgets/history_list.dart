import 'package:flutter/material.dart';

import '../../../../shared/dummy/dummy_data.dart' show formatThousands;
import '../../../../shared/theme/greenloop_theme.dart';
import '../../data/reward_service.dart';
import 'reward_common.dart';

class RewardHistoryCard extends StatelessWidget {
  const RewardHistoryCard({super.key, required this.entries});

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
                height: 1,
                thickness: 1,
                color: GreenLoopColors.cardBorder,
              ),
            RewardHistoryRow(entry: entries[i]),
          ],
        ],
      ),
    );
  }
}

class RewardHistoryRow extends StatelessWidget {
  const RewardHistoryRow({super.key, required this.entry});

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
                Text(entry.description, style: rewardText(12, FontWeight.w600)),
                if (date != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    formatShortDate(date),
                    style: rewardText(
                      10,
                      FontWeight.w400,
                      color: GreenLoopColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Text(
            gained
                ? '+${formatThousands(entry.pointsDelta)}'
                : '−${formatThousands(-entry.pointsDelta)}',
            style: rewardText(
              14,
              FontWeight.w700,
              color: gained ? GreenLoopColors.green500 : GreenLoopColors.red,
            ),
          ),
        ],
      ),
    );
  }
}
