import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/widgets/greenloop_widgets.dart';
import '../../../../shared/dummy/dummy_data.dart' show formatThousands;
import '../../../../shared/theme/greenloop_theme.dart';
import '../../data/reward_service.dart' show rewardWholesaleMinItems;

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

/// Salin kode voucher ke clipboard dengan getar ringan dan snackbar.
void copyVoucherCode(BuildContext context, String code) {
  Clipboard.setData(ClipboardData(text: code));
  HapticFeedback.mediumImpact();
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text('Kode $code disalin. Tempel di kolom voucher.')),
    );
}

String voucherDisplayLabel(String title, String valueLabel) =>
    title.isNotEmpty ? title : valueLabel;

/// Syarat pakai voucher saat checkout, null bila tanpa syarat.
String? voucherUsageNote({required String kind, required int minimumSubtotal}) {
  final notes = [
    if (kind == 'wholesale')
      'Khusus pesanan grosir B2B (min. $rewardWholesaleMinItems produk).',
    if (minimumSubtotal > 0)
      'Minimal belanja Rp ${formatThousands(minimumSubtotal)}.',
  ];
  return notes.isEmpty ? null : notes.join(' ');
}

/// Ringkasan masa berlaku katalog dari `valid_days` tiap voucher:
/// "Berlaku 30 hari" bila sama semua, "Berlaku 14–30 hari" bila berbeda,
/// null bila katalog kosong.
String? voucherValidityLabel(Iterable<int> validDays) {
  final days = validDays.where((d) => d > 0).toList();
  if (days.isEmpty) return null;
  days.sort();
  final shortest = days.first;
  final longest = days.last;
  return shortest == longest
      ? 'Berlaku $shortest hari'
      : 'Berlaku $shortest–$longest hari';
}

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

/// "1 Des 2026, 19.05".
String formatDateTime(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${formatShortDate(date, withYear: true)}, '
      '${two(date.hour)}.${two(date.minute)}';
}

/// Penanda bahwa yang tampil adalah data tersimpan, bukan data terbaru server.
class RewardOfflineBanner extends StatelessWidget {
  const RewardOfflineBanner({
    required this.savedAt,
    required this.offline,
    super.key,
  });

  final DateTime savedAt;

  /// true: server tidak terjangkau. false: sedang memperbarui di belakang.
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final color = offline ? GreenLoopColors.red : GreenLoopColors.green700;
    return Container(
      key: const Key('reward-offline-banner'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: offline ? const Color(0xFFFFF4E5) : GreenLoopColors.green100,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            offline ? LucideIcons.cloudOff : LucideIcons.refreshCw,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              offline
                  ? 'Mode offline · Data terakhir: ${formatDateTime(savedAt)}. '
                        'Tukar voucher aktif lagi setelah tersambung.'
                  : 'Data terakhir: ${formatDateTime(savedAt)} · memperbarui…',
              style: rewardText(11, FontWeight.w500, color: color, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

/// Garis pegangan di atas bottom sheet.
class RewardSheetHandle extends StatelessWidget {
  const RewardSheetHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 40,
      height: 4,
      decoration: BoxDecoration(
        color: GreenLoopColors.cardBorder,
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );
}
