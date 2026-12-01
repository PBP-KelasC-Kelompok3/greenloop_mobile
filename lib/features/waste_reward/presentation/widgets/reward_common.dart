import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/widgets/greenloop_widgets.dart';
import '../../../../shared/theme/greenloop_theme.dart';

/// "26 Sep" atau "18 Des 2026".
String formatShortDate(DateTime date, {bool withYear = false}) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final text = '${date.day} ${months[date.month - 1]}';
  return withYear ? '$text ${date.year}' : text;
}

TextStyle rewardText(
  double size,
  FontWeight weight, {
  Color color = GreenLoopColors.textInk,
  double height = 1.5,
}) => GreenLoopTypography.style(size, weight, color: color, height: height);

void copyVoucherCode(BuildContext context, String code) {
  Clipboard.setData(ClipboardData(text: code));
  ScaffoldMessenger.maybeOf(context)
      ?.showSnackBar(SnackBar(content: Text('Kode $code disalin')));
}

String voucherDisplayLabel(String title, String valueLabel) =>
    title.isNotEmpty ? title : valueLabel;

class RewardSectionTitle extends StatelessWidget {
  const RewardSectionTitle({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: rewardText(
              15,
              FontWeight.w700,
              color: GreenLoopColors.green900,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class RewardEmptyNote extends StatelessWidget {
  const RewardEmptyNote(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GreenLoopColors.cardBorder),
      ),
      child: Text(
        message,
        style: rewardText(
          12,
          FontWeight.w400,
          color: GreenLoopColors.textMuted,
        ),
      ),
    );
  }
}

class RewardLoadError extends StatelessWidget {
  const RewardLoadError({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              LucideIcons.cloudOff,
              size: 36,
              color: GreenLoopColors.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              'Data reward belum bisa dimuat',
              textAlign: TextAlign.center,
              style: rewardText(
                15,
                FontWeight.w700,
                color: GreenLoopColors.green900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              key: const Key('reward-error'),
              textAlign: TextAlign.center,
              style: rewardText(
                12,
                FontWeight.w400,
                color: GreenLoopColors.textMuted,
              ),
            ),
            const SizedBox(height: 16),
            GreenLoopButton(label: 'Coba Lagi', onPressed: onRetry),
          ],
        ),
      ),
    );
  }
}
