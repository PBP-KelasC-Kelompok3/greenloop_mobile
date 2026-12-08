import 'package:flutter/material.dart';

/// Applies modest viewport-aware text sizing while preserving platform scaling.
class MobileViewportFrame extends StatelessWidget {
  const MobileViewportFrame({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final responsiveScale = (1 + (width - 390) / (1200 - 390) * 0.12).clamp(
        1.0,
        1.12,
      );
      final media = MediaQuery.of(context);
      final platformScale = media.textScaler.scale(14) / 14;

      return MediaQuery(
        data: media.copyWith(
          textScaler: TextScaler.linear(platformScale * responsiveScale),
        ),
        child: child,
      );
    },
  );
}
