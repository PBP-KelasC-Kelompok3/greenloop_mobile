import 'package:flutter/material.dart';

import '../../../shared/theme/greenloop_theme.dart';
import '../services/auth_service.dart';
import 'auth_pages.dart';

class IntroSplashPage extends StatefulWidget {
  const IntroSplashPage({this.authService, super.key});

  final AuthService? authService;

  @override
  State<IntroSplashPage> createState() => _IntroSplashPageState();
}

class _IntroSplashPageState extends State<IntroSplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _logoEntrance;
  late final Animation<double> _wordmarkReveal;
  late final Animation<double> _fadeOut;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2450),
    );
    _logoEntrance = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, .42, curve: Curves.easeOutCubic),
    );
    _wordmarkReveal = CurvedAnimation(
      parent: _controller,
      curve: const Interval(.34, .7, curve: Curves.easeOutCubic),
    );
    _fadeOut = CurvedAnimation(
      parent: _controller,
      curve: const Interval(.84, 1, curve: Curves.easeIn),
    );
    _controller.addStatusListener(_onAnimationStatus);
    _controller.forward();
  }

  void _onAnimationStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    Navigator.of(context).pushReplacement<void, void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 320),
        pageBuilder: (_, _, _) => WelcomePage(authService: widget.authService),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: child,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller
      ..removeStatusListener(_onAnimationStatus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final entrance = _logoEntrance.value;
          final reveal = _wordmarkReveal.value;
          final opacity = 1 - _fadeOut.value;
          return Opacity(
            opacity: opacity,
            child: Center(
              child: Transform.translate(
                offset: Offset(0, 46 * (1 - entrance)),
                child: Opacity(
                  opacity: entrance,
                  child: Transform.scale(
                    scale: .9 + .1 * entrance,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Transform.translate(
                          offset: Offset(-7 * reveal, 0),
                          child: Image.asset(
                            'assets/images/greenloop_logo_mark.png',
                            width: 76,
                            height: 40,
                            fit: BoxFit.contain,
                          ),
                        ),
                        ClipRect(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            widthFactor: reveal,
                            child: Transform.translate(
                              offset: Offset(18 * (1 - reveal), 0),
                              child: Opacity(
                                opacity: reveal,
                                child: const SizedBox(
                                  width: 158,
                                  child: Text.rich(
                                    TextSpan(
                                      children: [
                                        TextSpan(
                                          text: 'Green',
                                          style: TextStyle(
                                            color: GreenLoopColors.green900,
                                          ),
                                        ),
                                        TextSpan(
                                          text: 'Loop',
                                          style: TextStyle(
                                            color: GreenLoopColors.green500,
                                          ),
                                        ),
                                      ],
                                    ),
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontFamily: GreenLoopTypography.fontFamily,
                                      fontSize: 27,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -.5,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}
