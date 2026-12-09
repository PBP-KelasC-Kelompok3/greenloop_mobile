import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/features/auth/presentation/auth_pages.dart';
import 'package:greenloop_mobile/features/auth/presentation/delete_account_action.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:greenloop_mobile/features/profile/presentation/profile_pages.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _app(Widget child, {double textScale = 1}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: child,
);

void main() {
  testWidgets('Landing, login, and register adapt across screen classes', (
    tester,
  ) async {
    final authService = AuthService(
      apiClient: ApiClient(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'total_waste_kg': 1250,
              'carbon_reduction_kg': 850,
              'partner_count': 32,
              'completed_pickups': 45,
              'points_per_kg': 5,
              'monthly': <Object>[],
            }),
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      ),
    );

    for (final size in <Size>[
      const Size(390, 844),
      const Size(768, 1024),
      const Size(1032, 900),
      const Size(1440, 900),
    ]) {
      _setViewport(tester, size);

      await tester.pumpWidget(_app(LoginPage(authService: authService)));
      await tester.pumpAndSettle();
      final loginField = tester.getRect(find.byKey(const Key('login-email')));
      expect(loginField.width, greaterThan(250));
      expect(loginField.width, lessThanOrEqualTo(size.width));
      expect(tester.takeException(), isNull, reason: 'Login at $size');

      await tester.pumpWidget(
        _app(
          RegisterPage(
            authService: authService,
            initialRole: PublicRegistrationRole.mitra,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final registerList = tester.getRect(
        find.byKey(const Key('register-form-list')),
      );
      expect(registerList.width, lessThanOrEqualTo(size.width));
      expect(tester.takeException(), isNull, reason: 'Register at $size');

      await tester.pumpWidget(
        _app(WelcomePage(authService: authService, skipSessionCheck: true)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Landing at $size');

      if (size.width >= 1024) {
        expect(find.text('Cara Kerja'), findsOneWidget);
        expect(find.text('Gabung jadi Mitra GreenLoop'), findsNothing);
      }
    }
  });

  group('Adaptive auth and profile layouts', () {
    for (final size in <Size>[
      const Size(320, 740),
      const Size(844, 390),
      const Size(800, 1280),
      const Size(1280, 800),
    ]) {
      testWidgets('Register fits viewport ${size.width}x${size.height}', (
        tester,
      ) async {
        _setViewport(tester, size);
        await tester.pumpWidget(
          _app(const RegisterPage(initialRole: PublicRegistrationRole.mitra)),
        );
        await tester.pumpAndSettle();

        final form = tester.getRect(
          find.byKey(const Key('register-form-list')),
        );
        expect(form.width, lessThanOrEqualTo(960));
        expect(form.width, lessThanOrEqualTo(size.width));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Register remains usable with larger text scaling', (
      tester,
    ) async {
      _setViewport(tester, const Size(360, 740));
      await tester.pumpWidget(
        _app(
          const RegisterPage(initialRole: PublicRegistrationRole.mitra),
          textScale: 1.5,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('register-form-list')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Profile and edit profile are bounded on desktop', (
      tester,
    ) async {
      _setViewport(tester, const Size(1440, 900));
      await tester.pumpWidget(_app(const ProfilePage(role: UserRole.consumer)));
      final profile = tester.getRect(
        find.byKey(const Key('profile-content-list')),
      );
      expect(profile.width, lessThanOrEqualTo(900));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _app(const EditProfilePage(role: UserRole.consumer)),
      );
      await tester.pumpAndSettle();
      final form = tester.getRect(
        find.byKey(const Key('edit-profile-form-list')),
      );
      expect(form.width, lessThanOrEqualTo(600));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Delete account dialog fits a narrow viewport with keyboard inset',
      (tester) async {
        _setViewport(tester, const Size(360, 740));
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 328,
                  child: DeleteAccountAction(authService: defaultAuthService),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const Key('delete-account-button')));
        await tester.pumpAndSettle();

        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        await tester.pumpAndSettle();

        final dialogSurface = find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(Material),
            )
            .first;
        final dialog = tester.getRect(dialogSurface);
        expect(dialog.width, lessThanOrEqualTo(328));
        expect(dialog.left, greaterThanOrEqualTo(0));
        expect(dialog.right, lessThanOrEqualTo(360));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
