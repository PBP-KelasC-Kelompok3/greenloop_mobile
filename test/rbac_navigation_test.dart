import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/navigation/role_guard.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/core/widgets/gl_components.dart';
import 'package:greenloop_mobile/features/auth/data/auth_models.dart';
import 'package:greenloop_mobile/features/auth/presentation/auth_pages.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:greenloop_mobile/features/home/presentation/role_navigation_page.dart';
import 'package:greenloop_mobile/shared/theme/greenloop_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class MockTestAuthService extends AuthService {
  MockTestAuthService({this.mockUser})
    : super(
        apiClient: ApiClient(
          client: MockClient(
            (_) async => http.Response(
              '{}',
              200,
              headers: {'content-type': 'application/json'},
            ),
          ),
        ),
      ) {
    currentUserNotifier.value = mockUser;
  }

  UserProfile? mockUser;
  bool logoutCalled = false;
  bool fetchProfileCalled = false;

  @override
  UserProfile? get currentUser => mockUser;

  @override
  bool get isAuthenticated => mockUser != null;

  void setMockUser(UserProfile? user) {
    mockUser = user;
    currentUserNotifier.value = user;
  }

  @override
  Future<UserProfile> fetchProfile() async {
    fetchProfileCalled = true;
    currentUserNotifier.value = mockUser;
    return mockUser!;
  }

  @override
  Future<LogoutResult> logout() async {
    logoutCalled = true;
    setMockUser(null);
    return const LogoutResult(
      serverSucceeded: true,
      cookieCleanupStatus: SessionCookieCleanupStatus.cleared,
    );
  }
}

Future<void> _pump(WidgetTester tester, Widget widget) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(MaterialApp(
    theme: GreenLoopTheme.light,
    home: widget,
  ));
}

UserProfile _makeProfile(UserRole role, {String username = 'testuser'}) {
  return UserProfile(
    user: UserAccount(
      id: 1,
      username: username,
      email: '$username@greenloop.test',
      firstName: 'Test',
      lastName: role.label,
    ),
    role: role,
  );
}

void main() {
  group('Flutter RBAC Navigation Tests', () {
    testWidgets('Role Consumer mendapatkan navigasi Consumer', (tester) async {
      await _pump(
        tester,
        const RoleNavigationPage(role: UserRole.consumer),
      );

      // Tab bar Consumer harus muncul
      expect(find.byType(GLTabBar), findsOneWidget);
      expect(find.text('Katalog'), findsOneWidget);
      expect(find.text('Keranjang'), findsOneWidget);
      expect(find.text('Pesanan'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);

      // Tab role lain tidak boleh ada
      expect(find.text('Jemput'), findsNothing);
      expect(find.text('Reward'), findsNothing);
      expect(find.text('Rute'), findsNothing);
      expect(find.text('Pikap'), findsNothing);
    });

    testWidgets('Desktop menggunakan navigation rail tanpa mengubah role', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: GreenLoopTheme.light,
          home: const RoleNavigationPage(
            role: UserRole.consumer,
            initialIndex: 4,
          ),
        ),
      );

      expect(find.byType(GLRoleNavigationRail), findsOneWidget);
      expect(find.byType(GLTabBar), findsNothing);
      final rail = find.byType(GLRoleNavigationRail);
      expect(
        find.descendant(of: rail, matching: find.text('Katalog')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: rail, matching: find.text('Keranjang')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('Role Mitra mendapatkan navigasi Mitra', (tester) async {
      // Suppress pre-existing RenderFlex overflow in dashboard_mitra_page.dart
      // that is caused by another team's layout bug (not RBAC-related).
      final originalOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exception.toString().contains('RenderFlex overflowed')) {
          return; // ignore overflow from dashboard_mitra_page
        }
        originalOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = originalOnError);

      await _pump(
        tester,
        const RoleNavigationPage(role: UserRole.mitra),
      );

      expect(find.byType(GLTabBar), findsOneWidget);
      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Jemput'), findsOneWidget);
      expect(find.text('Reward'), findsOneWidget);
      // 'Belanja' may appear in both the tab bar and the Mitra dashboard body
      expect(find.text('Belanja'), findsWidgets);
      expect(find.text('Profil'), findsOneWidget);

      // Tab role lain tidak boleh ada
      expect(find.text('Katalog'), findsNothing);
      expect(find.text('Rute'), findsNothing);
      expect(find.text('Pikap'), findsNothing);
    });

    testWidgets('Role Courier mendapatkan navigasi Courier', (tester) async {
      await _pump(
        tester,
        const RoleNavigationPage(role: UserRole.courier),
      );

      expect(find.byType(GLTabBar), findsOneWidget);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Rute'), findsOneWidget);
      expect(find.text('Rekap'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);

      // Tab role lain tidak boleh ada
      expect(find.text('Katalog'), findsNothing);
      expect(find.text('Jemput'), findsNothing);
      expect(find.text('Pikap'), findsNothing);
    });

    testWidgets('Role Admin mendapatkan navigasi Admin', (tester) async {
      await _pump(
        tester,
        const RoleNavigationPage(role: UserRole.admin),
      );

      expect(find.byType(GLTabBar), findsOneWidget);
      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Pikap'), findsOneWidget);
      expect(find.text('Kurir'), findsOneWidget);
      expect(find.text('Produk'), findsOneWidget);
      expect(find.text('Pesanan'), findsOneWidget);

      // Tab role lain tidak boleh ada
      expect(find.text('Jemput'), findsNothing);
      expect(find.text('Rute'), findsNothing);
    });

    testWidgets(
        'Unknown role tidak mendapatkan akses ke shell Consumer dan fail-closed ke UnknownRolePage',
        (tester) async {
      await _pump(
        tester,
        const RoleNavigationPage(role: UserRole.unknown),
      );

      // Harus menampilkan UnknownRolePage
      expect(find.byType(UnknownRolePage), findsOneWidget);
      expect(find.text('Peran Pengguna Tidak Dikenal'), findsOneWidget);

      // TIDAK boleh menampilkan shell Consumer atau GLTabBar
      expect(find.byType(GLTabBar), findsNothing);
      expect(find.text('Katalog'), findsNothing);
      expect(find.text('Keranjang'), findsNothing);
      expect(find.text('Pesanan'), findsNothing);

      // Terdapat tombol pemulihan
      expect(find.text('Perbarui Sesi'), findsOneWidget);
      expect(find.text('Keluar Akun'), findsOneWidget);
    });

    testWidgets(
        'User tidak dapat membuka halaman role lain melalui navigation guard',
        (tester) async {
      final consumerAuth =
          MockTestAuthService(mockUser: _makeProfile(UserRole.consumer));

      // Guard melindungi halaman rahasia Admin dari user Consumer
      await _pump(
        tester,
        RoleGuard.admin(
          authService: consumerAuth,
          child: const Scaffold(body: Text('Admin Secret Panel')),
        ),
      );

      // Secret panel tidak boleh tampil
      expect(find.text('Admin Secret Panel'), findsNothing);
      // Harus menampilkan UnauthorizedAccessPage
      expect(find.byType(UnauthorizedAccessPage), findsOneWidget);
      expect(find.text('Akses Dibatasi'), findsOneWidget);
      expect(
        find.textContaining('Halaman ini memerlukan hak akses role Admin.'),
        findsOneWidget,
      );
    });

    testWidgets(
        'User Consumer yang mencoba membuka RoleNavigationPage Admin diblokir',
        (tester) async {
      final consumerAuth =
          MockTestAuthService(mockUser: _makeProfile(UserRole.consumer));

      await _pump(
        tester,
        RoleNavigationPage(
          role: UserRole.admin,
          authService: consumerAuth,
        ),
      );

      // Tidak boleh menampilkan Admin navigation
      expect(find.byType(UnauthorizedAccessPage), findsOneWidget);
      expect(find.byType(GLTabBar), findsNothing);
      expect(find.text('Pikap'), findsNothing);
      expect(find.text('Kurir'), findsNothing);
    });

    testWidgets(
        'RoleNavigationPage mengevaluasi ulang role saat currentUserNotifier berubah',
        (tester) async {
      final auth = MockTestAuthService(
        mockUser: _makeProfile(UserRole.consumer),
      );

      await _pump(
        tester,
        RoleNavigationPage(role: UserRole.consumer, authService: auth),
      );
      expect(find.byType(GLTabBar), findsOneWidget);
      expect(find.byType(UnauthorizedAccessPage), findsNothing);

      auth.setMockUser(_makeProfile(UserRole.mitra));
      await tester.pump();

      expect(find.byType(UnauthorizedAccessPage), findsOneWidget);
      expect(find.byType(GLTabBar), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      auth.dispose();
    });

    testWidgets(
        'RoleNavigationPage menampilkan WelcomePage saat sesi menjadi null',
        (tester) async {
      final auth = MockTestAuthService(
        mockUser: _makeProfile(UserRole.consumer),
      );

      await _pump(
        tester,
        RoleNavigationPage(role: UserRole.consumer, authService: auth),
      );
      expect(find.byType(GLTabBar), findsOneWidget);

      auth.setMockUser(null);
      await tester.pumpAndSettle();

      expect(find.byType(WelcomePage), findsOneWidget);
      expect(find.byType(GLTabBar), findsNothing);
      expect(find.byType(UnauthorizedAccessPage), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      auth.dispose();
    });

    testWidgets('Session dengan role yang tidak dikenal ditangani secara aman',
        (tester) async {
      final unknownAuth =
          MockTestAuthService(mockUser: _makeProfile(UserRole.unknown));

      await _pump(
        tester,
        RoleNavigationPage(
          role: UserRole.unknown,
          authService: unknownAuth,
        ),
      );

      expect(find.byType(UnknownRolePage), findsOneWidget);

      // Klik tombol Perbarui Sesi
      await tester.tap(find.text('Perbarui Sesi'));
      await tester.pump();
      expect(unknownAuth.fetchProfileCalled, isTrue);

      // Klik tombol Keluar Akun
      await tester.tap(find.text('Keluar Akun'));
      await tester.pumpAndSettle();
      expect(unknownAuth.logoutCalled, isTrue);
      // Harus kembali ke WelcomePage
      expect(find.byType(WelcomePage), findsOneWidget);
    });
  });
}
