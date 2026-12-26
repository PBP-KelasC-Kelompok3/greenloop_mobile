import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../features/auth/presentation/intro_splash_page.dart';
import '../features/auth/services/auth_service.dart';
import '../shared/theme/greenloop_theme.dart';

class GreenLoopApp extends StatelessWidget {
  const GreenLoopApp({this.authService, super.key});

  final AuthService? authService;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GreenLoop',
      debugShowCheckedModeBanner: false,
      // Kalender dan teks bawaan Flutter ikut berbahasa Indonesia.
      locale: const Locale('id'),
      supportedLocales: const [Locale('id')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: GreenLoopTheme.light,
      // Android 12+ stretches the whole page when it is pulled past its end.
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        overscroll: false,
      ),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        if (media.size.shortestSide >= 600) return child ?? const SizedBox();
        return MediaQuery(
          data: media.copyWith(
            textScaler: GreenLoopMobileTextScaler(media.textScaler),
          ),
          child: child ?? const SizedBox(),
        );
      },
      home: IntroSplashPage(authService: authService),
    );
  }
}
