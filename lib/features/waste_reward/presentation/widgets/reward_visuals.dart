import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../shared/dummy/dummy_data.dart' show formatThousands;
import '../../../../shared/theme/greenloop_theme.dart';

/// Durasi animasi angka dan progres poin.
const rewardValueAnimation = Duration(milliseconds: 600);

/// [duration], atau nol bila pengguna menyalakan "kurangi animasi" di
/// pengaturan aksesibilitas perangkat.
Duration rewardMotion(BuildContext context, Duration duration) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;

/// Angka poin yang "berjalan" dari nilai lama ke nilai baru saat berubah
/// (mis. setelah tukar voucher atau poin setoran masuk).
class AnimatedPoints extends StatelessWidget {
  const AnimatedPoints({required this.value, this.style, super.key});

  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    // Pembaca layar langsung membacakan nilai akhir, bukan angka transisi.
    return Semantics(
      label: '${formatThousands(value)} poin',
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: value.toDouble()),
          duration: rewardMotion(context, rewardValueAnimation),
          curve: Curves.easeOutCubic,
          builder: (context, animated, _) =>
              Text(formatThousands(animated.round()), style: style),
        ),
      ),
    );
  }
}

/// Cincin progres level yang digambar sendiri dengan [CustomPainter], beranimasi
/// halus setiap persentase berubah.
class LevelProgressRing extends StatelessWidget {
  const LevelProgressRing({
    required this.progress,
    this.size = 60,
    this.strokeWidth = 6,
    this.color = GreenLoopColors.lime,
    this.trackColor = const Color(0x33FFFFFF),
    super.key,
  });

  /// 0–100.
  final int progress;
  final double size;
  final double strokeWidth;
  final Color color;
  final Color trackColor;

  @override
  Widget build(BuildContext context) {
    final percent = progress.clamp(0, 100);
    return Semantics(
      label: 'Progres level',
      value: '$percent persen',
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: percent / 100),
          duration: rewardMotion(context, rewardValueAnimation),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) => SizedBox.square(
            dimension: size,
            child: CustomPaint(
              painter: _RingPainter(
                value: value,
                strokeWidth: strokeWidth,
                color: color,
                trackColor: trackColor,
              ),
              child: Center(
                child: FittedBox(
                  child: Padding(
                    padding: EdgeInsets.all(strokeWidth + 2),
                    child: Text(
                      '${(value * 100).round()}%',
                      key: const Key('level-ring-label'),
                      style: GreenLoopTypography.style(
                        13,
                        FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.value,
    required this.strokeWidth,
    required this.color,
    required this.trackColor,
  });

  final double value;
  final double strokeWidth;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(strokeWidth / 2);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = trackColor;
    canvas.drawArc(arcRect, 0, math.pi * 2, false, track);
    if (value <= 0) return;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 1.5,
        colors: [color.withValues(alpha: 0.55), color],
      ).createShader(rect);
    canvas.drawArc(arcRect, -math.pi / 2, math.pi * 2 * value, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value ||
      old.color != color ||
      old.trackColor != trackColor ||
      old.strokeWidth != strokeWidth;
}

/// Bentuk tiket: sudut membulat dengan potongan setengah lingkaran di kiri
/// dan kanan, setinggi [notchFromBottom] dari bawah (batas sobekan tiket).
class TicketShapeBorder extends ShapeBorder {
  const TicketShapeBorder({
    this.radius = 16,
    this.notchRadius = 8,
    this.notchFromBottom = 46,
    this.side = BorderSide.none,
  });

  final double radius;
  final double notchRadius;
  final double notchFromBottom;
  final BorderSide side;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);

  Path _path(Rect rect) {
    final notchY = (rect.bottom - notchFromBottom).clamp(
      rect.top + radius + notchRadius,
      rect.bottom - radius - notchRadius,
    );
    final r = Radius.circular(radius);
    return Path()
      ..moveTo(rect.left + radius, rect.top)
      ..lineTo(rect.right - radius, rect.top)
      ..arcToPoint(Offset(rect.right, rect.top + radius), radius: r)
      ..lineTo(rect.right, notchY - notchRadius)
      ..arcToPoint(
        Offset(rect.right, notchY + notchRadius),
        radius: Radius.circular(notchRadius),
        clockwise: false,
      )
      ..lineTo(rect.right, rect.bottom - radius)
      ..arcToPoint(Offset(rect.right - radius, rect.bottom), radius: r)
      ..lineTo(rect.left + radius, rect.bottom)
      ..arcToPoint(Offset(rect.left, rect.bottom - radius), radius: r)
      ..lineTo(rect.left, notchY + notchRadius)
      ..arcToPoint(
        Offset(rect.left, notchY - notchRadius),
        radius: Radius.circular(notchRadius),
        clockwise: false,
      )
      ..lineTo(rect.left, rect.top + radius)
      ..arcToPoint(Offset(rect.left + radius, rect.top), radius: r)
      ..close();
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _path(rect.deflate(side.width));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width == 0) return;
    canvas.drawPath(_path(rect.deflate(side.width / 2)), side.toPaint());
  }

  @override
  ShapeBorder scale(double t) => TicketShapeBorder(
    radius: radius * t,
    notchRadius: notchRadius * t,
    notchFromBottom: notchFromBottom * t,
    side: side.scale(t),
  );
}

/// Garis putus-putus horizontal (garis sobek tiket).
class DashedDivider extends StatelessWidget {
  const DashedDivider({
    this.color = GreenLoopColors.cardBorder,
    this.dash = 5,
    this.gap = 4,
    super.key,
  });

  final Color color;
  final double dash;
  final double gap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 1,
    width: double.infinity,
    child: CustomPaint(painter: _DashPainter(color, dash, gap)),
  );
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color, this.dash, this.gap);

  final Color color;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(math.min(x + dash, size.width), 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) =>
      old.color != color || old.dash != dash || old.gap != gap;
}

/// Placeholder abu-abu berkilau selama data pertama kali dimuat.
class RewardSkeleton extends StatefulWidget {
  const RewardSkeleton({super.key});

  @override
  State<RewardSkeleton> createState() => _RewardSkeletonState();
}

class _RewardSkeletonState extends State<RewardSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Kilau berulang dimatikan bila pengguna meminta animasi dikurangi.
    if (MediaQuery.disableAnimationsOf(context)) {
      _shimmer
        ..stop()
        ..value = 0;
    } else if (!_shimmer.isAnimating) {
      _shimmer.repeat();
    }
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  Widget _block(double height, {double? width, double radius = 16}) =>
      Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
          color: const Color(0xFFE6ECE7),
          borderRadius: BorderRadius.circular(radius),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final skeleton = AnimatedBuilder(
      animation: _shimmer,
      builder: (context, child) {
        final t = _shimmer.value * 3 - 1; // geser kilau dari kiri ke kanan
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(t - 1, 0),
            end: Alignment(t + 1, 0),
            colors: const [
              Color(0x00FFFFFF),
              Color(0x99FFFFFF),
              Color(0x00FFFFFF),
            ],
          ).createShader(bounds),
          child: child,
        );
      },
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        children: [
          _block(150, radius: 20),
          const SizedBox(height: 12),
          _block(42, radius: 12),
          const SizedBox(height: 16),
          _block(16, width: 180, radius: 6),
          const SizedBox(height: 12),
          SizedBox(
            height: 150,
            child: Row(
              children: [
                Expanded(child: _block(150)),
                const SizedBox(width: 10),
                Expanded(child: _block(150)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _block(16, width: 120, radius: 6),
          const SizedBox(height: 12),
          _block(70),
        ],
      ),
    );
    return Semantics(
      label: 'Memuat data reward',
      liveRegion: true,
      child: ExcludeSemantics(child: skeleton),
    );
  }
}
