import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/features/auth/presentation/auth_pages.dart';
import 'package:greenloop_mobile/features/auth/presentation/delete_account_action.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:greenloop_mobile/features/profile/presentation/profile_pages.dart';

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
        expect(form.width, lessThanOrEqualTo(800));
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
