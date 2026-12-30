import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../format_labels.dart';
import '../theme/greenloop_theme.dart';

/// Dialog sukses pembayaran yang dipakai bersama oleh checkout Mitra dan Consumer.
class PaymentCelebrationDialog extends StatefulWidget {
  const PaymentCelebrationDialog({
    required this.orderId,
    required this.amount,
    super.key,
  });

  final String orderId;
  final int amount;

  @override
  State<PaymentCelebrationDialog> createState() =>
      _PaymentCelebrationDialogState();
}

class _PaymentCelebrationDialogState extends State<PaymentCelebrationDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: GreenLoopColors.surface,
    contentPadding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
    content: SizedBox(
      width: 300,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 112,
            width: double.infinity,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) => CustomPaint(
                    size: const Size(300, 112),
                    painter: _ConfettiPainter(_controller.value),
                  ),
                ),
                Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    color: GreenLoopColors.mint,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: GreenLoopColors.forest2,
                    size: 38,
                  ),
                ),
              ],
            ),
          ),
          const Text(
            'Pembayaran berhasil!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: GreenLoopColors.forest2,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Pesanan ${orderCodeLabel(widget.orderId)} sudah dibayar. Kami akan menyiapkannya untukmu.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              color: GreenLoopColors.muted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            _money(widget.amount),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Lanjutkan'),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter(this.progress);
  final double progress;
  static const _colors = [
    Color(0xFF1E8A5B),
    Color(0xFFB5E07A),
    Color(0xFFE8A72E),
    Color(0xFF4C9CD3),
    Color(0xFFF07868),
    Color(0xFF8C69C6),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (var index = 0; index < 36; index++) {
      final seed = index * 37.17;
      final x = (seed * 13.13 % 100) / 100 * size.width;
      final phase = (progress + (index * .071)) % 1;
      final y = phase * size.height;
      final drift = math.sin((phase * 7 + index) * math.pi) * 8;
      final paint = Paint()
        ..color = _colors[index % _colors.length].withValues(
          alpha: (1 - phase * .55).clamp(.3, 1).toDouble(),
        );
      canvas.save();
      canvas.translate(x + drift, y);
      canvas.rotate(phase * 8 + index);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 5 + index % 4, height: 3),
          const Radius.circular(1),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

String _money(int value) =>
    'Rp ${value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';
