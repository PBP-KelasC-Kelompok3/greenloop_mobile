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

/// Baris di bawah riwayat: indikator memuat, error + coba lagi, tombol muat
/// lagi, atau keterangan bahwa semua riwayat sudah tampil.
class RewardHistoryFooter extends StatelessWidget {
  const RewardHistoryFooter({
    required this.loading,
    required this.hasMore,
    required this.shown,
    required this.onLoadMore,
    this.error,
    this.total,
    super.key,
  });

  final bool loading;
  final bool hasMore;
  final int shown;
  final int? total;
  final String? error;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (loading) {
      child = const SizedBox(
        key: Key('history-loading'),
        width: 20,
        height: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: GreenLoopColors.green700,
        ),
      );
    } else if (error != null) {
      child = TextButton(
        onPressed: onLoadMore,
        child: Text(
          '$error Ketuk untuk coba lagi.',
          textAlign: TextAlign.center,
          style: rewardText(11, FontWeight.w500, color: GreenLoopColors.red),
        ),
      );
    } else if (hasMore) {
      child = TextButton(
        key: const Key('history-load-more'),
        onPressed: onLoadMore,
        child: Text(
          'Muat lebih banyak',
          style: rewardText(
            12,
            FontWeight.w600,
            color: GreenLoopColors.green700,
          ),
        ),
      );
    } else if (shown > 0) {
      child = Text(
        'Semua riwayat sudah ditampilkan (${total ?? shown} entri)',
        style: rewardText(
          11,
          FontWeight.w400,
          color: GreenLoopColors.textMuted,
        ),
      );
    } else {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Center(child: child),
    );
  }
}
