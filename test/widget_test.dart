import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/app/app.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/core/network/session_cookie_store.dart';
import 'package:greenloop_mobile/core/widgets/gl_components.dart';
import 'package:greenloop_mobile/core/widgets/greenloop_widgets.dart';
import 'package:greenloop_mobile/features/admin/presentation/admin_dashboard_page.dart';
import 'package:greenloop_mobile/features/admin/presentation/admin_overview_page.dart';
import 'package:greenloop_mobile/features/admin/presentation/admin_profile_page.dart';
import 'package:greenloop_mobile/features/auth/presentation/auth_pages.dart';
import 'package:greenloop_mobile/features/auth/presentation/courier_pending_page.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:greenloop_mobile/features/consumer/presentation/consumer_profile_page.dart';
import 'package:greenloop_mobile/features/consumer/presentation/consumer_shop_pages.dart';
import 'package:greenloop_mobile/features/home/presentation/home_pages.dart';
import 'package:greenloop_mobile/features/impact/data/live_impact_service.dart';
import 'package:greenloop_mobile/features/mitra/presentation/mitra_edit_profile_page.dart';
import 'package:greenloop_mobile/features/profile/presentation/profile_pages.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FailingDeleteSessionCookieStore implements SessionCookieStore {
  final Map<SessionCookieName, String> values = {
    SessionCookieName.sessionId: 'saved-session',
  };

  @override
  Future<String?> read(Uri apiOrigin, SessionCookieName cookie) async =>
      values[cookie];

  @override
  Future<void> write(
    Uri apiOrigin,
    SessionCookieName cookie,
    String value,
  ) async {
    values[cookie] = value;
  }

  @override
  Future<void> delete(Uri apiOrigin, SessionCookieName cookie) async {
    throw StateError('secure storage delete failed');
  }
}

class _BrowserManagedLogoutApiClient extends ApiClient {
  _BrowserManagedLogoutApiClient({required this.logoutStatusCode});

  final int logoutStatusCode;

  @override
  Future<String> fetchCsrfToken({bool force = false}) async => 'csrf-token';

  @override
  Future<http.Response> post(
    String path, {
    Object? body,
    Map<String, String>? headers,
    bool requireCsrf = true,
  }) async {
    if (path == '/api/auth/login/') {
      return http.Response(
        jsonEncode({
          'profile': {
            'user': {
              'id': 31,
              'username': 'browser_user',
              'email': 'browser@example.com',
            },
            'role': 'consumer',
          },
        }),
        200,
      );
    }
    if (path == '/api/auth/logout/') {
      return http.Response('{"detail":"logout response"}', logoutStatusCode);
    }
    return http.Response('{}', 404);
  }

  @override
  Future<SessionCookieCleanupStatus> clearSessionCookie() async =>
      SessionCookieCleanupStatus.browserManaged;
}

class _LogoutScenarioApiClient extends ApiClient {
  _LogoutScenarioApiClient({
    required this.logoutStatusCode,
    required this.cookieCleanupStatus,
    this.failCookieCleanup = false,
  }) : super(client: MockClient((_) async => http.Response('{}', 404)));

  final int logoutStatusCode;
  final SessionCookieCleanupStatus cookieCleanupStatus;
  final bool failCookieCleanup;

  @override
  Future<String> fetchCsrfToken({bool force = false}) async => 'csrf-token';

  @override
  Future<http.Response> post(
    String path, {
    Object? body,
    Map<String, String>? headers,
    bool requireCsrf = true,
  }) async {
    if (path == '/api/auth/login/') {
      return http.Response(
        jsonEncode({
          'profile': {
            'user': {
              'id': 42,
              'username': 'logout_test_user',
              'email': 'logout@example.com',
            },
            'role': 'consumer',
          },
        }),
        200,
      );
    }
    if (path == '/api/auth/logout/') {
      return http.Response('{"detail":"logout response"}', logoutStatusCode);
    }
    return http.Response('{}', 404);
  }

  @override
  Future<SessionCookieCleanupStatus> clearSessionCookie() async {
    if (failCookieCleanup) throw StateError('cookie cleanup failed');
    return cookieCleanupStatus;
  }
}

Widget _logoutPageFor(String pageName, AuthService authService) =>
    switch (pageName) {
      'AdminProfilePage' => AdminProfilePage(authService: authService),
      'AdminOverviewPage' => AdminOverviewPage(authService: authService),
      'AdminDashboardPage' => AdminDashboardPage(authService: authService),
      'CourierPendingPage' => CourierPendingPage(authService: authService),
      'ConsumerProfilePage' => Scaffold(
        body: ConsumerProfilePage(authService: authService),
      ),
      _ => throw ArgumentError.value(pageName, 'pageName'),
    };

Future<void> _tapLogoutOnPage(WidgetTester tester, String pageName) async {
  final hasRepeatingAdminAnimation =
      pageName == 'AdminDashboardPage' ||
      pageName == 'AdminOverviewPage' ||
      pageName == 'AdminProfilePage';
  final logoutButton = pageName == 'AdminDashboardPage'
      ? find.byTooltip('Keluar')
      : pageName == 'ConsumerProfilePage'
      ? find.text('Keluar dari akun')
      : find.text('Keluar');
  if (logoutButton.evaluate().isEmpty) {
    final scrollViews = [
      find.byType(ListView),
      find.byType(SingleChildScrollView),
    ];
    for (final scrollView in scrollViews) {
      if (scrollView.evaluate().isEmpty) continue;
      final scrollables = find.descendant(
        of: scrollView.first,
        matching: find.byType(Scrollable),
      );
      if (scrollables.evaluate().isEmpty) continue;
      final scrollable = tester.state<ScrollableState>(scrollables.first);
      if (scrollable.position.hasContentDimensions) {
        scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
        if (hasRepeatingAdminAnimation) {
          await tester.pump(const Duration(milliseconds: 500));
        } else {
          await tester.pumpAndSettle();
        }
      }
      if (logoutButton.evaluate().isNotEmpty) break;
    }
  }
  expect(logoutButton, findsOneWidget, reason: '$pageName logout control');
  await tester.ensureVisible(logoutButton);
  await tester.tap(logoutButton);
  if (hasRepeatingAdminAnimation) {
    await tester.pump(const Duration(milliseconds: 500));
  } else {
    await tester.pumpAndSettle();
  }
}

Future<void> _runBrowserManagedLogout(
  WidgetTester tester, {
  required int serverStatus,
  required String expectedMessage,
}) async {
  final authService = AuthService(
    apiClient: _BrowserManagedLogoutApiClient(logoutStatusCode: serverStatus),
  );
  await authService.login(username: 'browser_user', password: 'secret');

  await tester.pumpWidget(
    MaterialApp(
      home: ProfilePage(role: UserRole.consumer, authService: authService),
    ),
  );
  await tester.ensureVisible(find.text('Keluar'));
  await tester.tap(find.text('Keluar'));
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('Keluar'),
    ),
  );
  await tester.pumpAndSettle();

  expect(find.byType(WelcomePage), findsOneWidget);
  expect(authService.isAuthenticated, isFalse);
  expect(find.text(expectedMessage), findsOneWidget);
  expect(find.textContaining('sesi tersimpan gagal dihapus'), findsNothing);
}

void main() {
  testWidgets('onboarding opens login and mitra registration', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const GreenLoopApp());

    for (var frame = 0;
        frame < 30 &&
            find.text('Ubah Limbah Organik Jadi Sabun yang Bermakna')
                .evaluate()
                .isEmpty;
        frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(
      find.text('Ubah Limbah Organik Jadi Sabun yang Bermakna'),
      findsOneWidget,
    );

    final loginButton = find.text('Masuk');
    await tester.ensureVisible(loginButton);
    await tester.tap(loginButton);
    await tester.pumpAndSettle();

    expect(find.text('Masuk ke GreenLoop'), findsOneWidget);
    expect(find.byKey(const Key('login-email')), findsOneWidget);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    final registerButton = find.text('Daftar Akun');
    await tester.ensureVisible(registerButton);
    await tester.tap(registerButton);
    await tester.pumpAndSettle();

    expect(find.text('Daftar Akun'), findsOneWidget);
    expect(find.text('Daftar sebagai Mitra'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Nama usaha'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('Nama usaha'), findsOneWidget);
    expect(find.text('Admin'), findsNothing);
  });

  testWidgets('login validates required fields', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginPage()));

    await tester.ensureVisible(find.text('Masuk'));
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    expect(find.text('Username wajib diisi.'), findsOneWidget);
    expect(find.text('Bagian ini wajib diisi.'), findsOneWidget);
  });

  testWidgets('login bootstrap failure offers retry without repeating login', (
    tester,
  ) async {
    var loginRequests = 0;
    var csrfRequests = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/api/auth/csrf/') {
        csrfRequests++;
        if (csrfRequests == 2) {
          return http.Response('{"detail":"Unavailable"}', 503);
        }
        return http.Response('{"csrf_token":"csrf"}', 200);
      }
      if (request.url.path == '/api/auth/login/') {
        loginRequests++;
        return http.Response(
          jsonEncode({
            'profile': {
              'user': {
                'id': 8,
                'username': 'login_retry',
                'email': 'retry@example.com',
              },
              'role': 'consumer',
            },
          }),
          200,
        );
      }
      return http.Response('{}', 404);
    });
    final authService = AuthService(apiClient: ApiClient(client: client));

    await tester.pumpWidget(
      MaterialApp(home: LoginPage(authService: authService)),
    );
    await tester.enterText(find.byKey(const Key('login-email')), 'login_retry');
    await tester.enterText(find.byKey(const Key('login-password')), 'secret');
    final loginSubmit = find.descendant(
      of: find.byType(LoginPage),
      matching: find.widgetWithText(GreenLoopButton, 'Masuk'),
    );
    tester.widget<GreenLoopButton>(loginSubmit).onPressed!.call();
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Login berhasil, tetapi persiapan sesi'),
      findsOneWidget,
    );
    expect(find.byType(RoleNavigationPage), findsNothing);
    expect(loginRequests, 1);

    tester
        .widget<TextButton>(
          find.byKey(const Key('login-retry-session-bootstrap')),
        )
        .onPressed!
        .call();
    await tester.pumpAndSettle();

    expect(find.byType(RoleNavigationPage), findsOneWidget);
    expect(loginRequests, 1);
    expect(authService.currentUser?.user.username, 'login_retry');
  });

  testWidgets('login navigates to RoleNavigationPage based on backend role', (
    tester,
  ) async {
    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/auth/csrf/') {
        return http.Response(
          jsonEncode({'csrf_token': 'csrf-123'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/api/auth/login/') {
        return http.Response(
          jsonEncode({
            'detail': 'Login berhasil.',
            'profile': {
              'user': {
                'id': 1,
                'username': 'budi',
                'email': 'budi@example.com',
                'first_name': 'Budi',
              },
              'role': 'courier',
              'courier_profile': {
                'plate_number': 'B 1234 KZT',
                'vehicle_type': 'Motor Box',
                'is_approved': true,
              },
            },
            'csrf_token': 'new-csrf',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('Not found', 404);
    });

    final authService = AuthService(
      apiClient: ApiClient(
        client: mockClient,
        cookieStore: MemorySessionCookieStore(),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(home: LoginPage(authService: authService)),
    );

    await tester.enterText(find.byKey(const Key('login-email')), 'budi');
    await tester.enterText(
      find.byKey(const Key('login-password')),
      'secret123',
    );
    await tester.ensureVisible(find.text('Masuk'));
    await tester.tap(find.text('Masuk'));
    for (var frame = 0;
        frame < 20 && find.byType(RoleNavigationPage).evaluate().isEmpty;
        frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Let the outgoing login route finish its transition after the role shell
    // has been inserted; the courier dashboard itself animates continuously.
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(LoginPage), findsNothing);
    expect(find.byType(RoleNavigationPage), findsOneWidget);
    expect(find.text('Halo, Budi'), findsOneWidget);
    expect(find.text('Kurir GreenLoop'), findsOneWidget);
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Rute'), findsOneWidget);
    expect(find.text('Rekap'), findsOneWidget);
  });

  testWidgets('registration fields follow selected role', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: RegisterPage()));

    expect(find.text('Admin'), findsNothing);
    await tester.tap(find.byKey(const Key('register-role-mitra')));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Nama usaha'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('Nama usaha'), findsOneWidget);
    expect(find.text('Nomor polisi'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Alamat lengkap'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('Alamat lengkap'), findsOneWidget);

    // Kembali ke bagian pilihan role.
    await tester.drag(find.byType(ListView), const Offset(0, 1400));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Kurir'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('register-role-courier')));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Nomor polisi'),
      200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('Nomor polisi'), findsOneWidget);
    expect(find.text('Nama usaha'), findsNothing);
  });

  testWidgets('registration navigates to RoleNavigationPage on success', (
    tester,
  ) async {
    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/auth/csrf/') {
        return http.Response(
          jsonEncode({'csrf_token': 'csrf-123'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/api/auth/register/') {
        return http.Response(
          jsonEncode({
            'detail': 'Registrasi berhasil.',
            'profile': {
              'user': {
                'id': 2,
                'username': 'newbie',
                'email': 'newbie@example.com',
              },
              'role': 'consumer',
              'mitra_profile': null,
              'courier_profile': null,
            },
            'csrf_token': 'reg-csrf',
          }),
          201,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/katalog/api/orders/') {
        return http.Response(
          jsonEncode(<Object>[]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/katalog/api/reviews/') {
        return http.Response(
          jsonEncode({'reviews': <Object>[]}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('Not found', 404);
    });

    final authService = AuthService(apiClient: ApiClient(client: mockClient));

    await tester.pumpWidget(
      MaterialApp(home: RegisterPage(authService: authService)),
    );

    for (final (key, value) in [
      (const Key('register-username'), 'newbie'),
      (const Key('register-email'), 'newbie@example.com'),
      (const Key('register-password1'), 'password123'),
      (const Key('register-password2'), 'password123'),
    ]) {
      final field = find.byKey(key);
      await tester.scrollUntilVisible(
        field,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(field, value);
    }

    await tester.tap(find.byKey(const Key('register-submit')));
    await tester.pumpAndSettle();

    expect(find.byType(RegisterPage), findsNothing);
    expect(find.byType(RoleNavigationPage), findsOneWidget);
    expect(find.byType(ConsumerDashboardPage), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ConsumerDashboardPage),
        matching: find.text('Beranda'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('public home displays Live Impact data from API', (tester) async {
    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/impact/') {
        return http.Response(
          jsonEncode({
            'total_waste_kg': 1250.0,
            'carbon_reduction_kg': 625.0,
            'partner_count': 12,
            'completed_pickups': 8,
            'points_per_kg': 5,
            'monthly': [
              {'label': 'Jul', 'year': 2026, 'month': 7, 'kg': 0, 'percent': 0},
              {'label': 'Agu', 'year': 2026, 'month': 8, 'kg': 0, 'percent': 0},
              {
                'label': 'Sep',
                'year': 2026,
                'month': 9,
                'kg': 250,
                'percent': 25,
              },
              {
                'label': 'Okt',
                'year': 2026,
                'month': 10,
                'kg': 0,
                'percent': 0,
              },
              {
                'label': 'Nov',
                'year': 2026,
                'month': 11,
                'kg': 0,
                'percent': 0,
              },
              {
                'label': 'Des',
                'year': 2026,
                'month': 12,
                'kg': 1000,
                'percent': 100,
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('Not found', 404);
    });
    final impactService = LiveImpactService(
      apiClient: ApiClient(client: mockClient),
    );

    await tester.pumpWidget(
      MaterialApp(home: PublicHomePage(impactService: impactService)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Live Impact'), findsOneWidget);
    expect(find.text('1.250 kg'), findsOneWidget);
    expect(find.text('625 kg CO₂e'), findsOneWidget);
    expect(find.textContaining('12.480'), findsNothing);

    final loginButton = find.text('Masuk ke akun');
    await tester.scrollUntilVisible(
      loginButton,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(loginButton);
    await tester.pumpAndSettle();

    expect(find.text('Masuk ke GreenLoop'), findsOneWidget);
  });

  testWidgets('mitra navigation opens profile and edit profile', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: RoleNavigationPage(role: UserRole.mitra)),
    );

    // Label tab dicari di dalam tab bar; Beranda Mitra juga punya shortcut
    // "Belanja".
    Finder tab(String label) =>
        find.descendant(of: find.byType(GLTabBar), matching: find.text(label));

    expect(tab('Jemput'), findsOneWidget);
    expect(tab('Belanja'), findsOneWidget);

    await tester.tap(tab('Profil'));
    await tester.pumpAndSettle();

    expect(find.text('Profil usaha mitra'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit profil'));
    await tester.pumpAndSettle();

    // Profil Mitra (halaman Filza) membuka form edit khusus Mitra.
    expect(find.byType(MitraEditProfilePage), findsOneWidget);
    expect(find.text('Nama usaha'), findsWidgets);
  });

  testWidgets('logout in ProfilePage logs out and returns to WelcomePage', (
    tester,
  ) async {
    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/auth/csrf/') {
        return http.Response(
          jsonEncode({'csrf_token': 'csrf-123'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/api/auth/login/') {
        return http.Response(
          jsonEncode({
            'detail': 'Login berhasil.',
            'profile': {
              'user': {
                'id': 1,
                'username': 'logout_user',
                'email': 'user@example.com',
              },
              'role': 'consumer',
            },
            'csrf_token': 'logout-csrf',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/api/auth/logout/') {
        return http.Response(
          jsonEncode({'detail': 'Logout berhasil.'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('Not found', 404);
    });

    final authService = AuthService(apiClient: ApiClient(client: mockClient));
    await authService.login(username: 'logout_user', password: 'password');
    expect(authService.isAuthenticated, isTrue);

    await tester.pumpWidget(
      MaterialApp(
        home: ProfilePage(role: UserRole.consumer, authService: authService),
      ),
    );

    expect(find.text('logout_user'), findsOneWidget);

    await tester.ensureVisible(find.text('Keluar'));
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();

    expect(find.text('Keluar dari akun?'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Keluar'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(WelcomePage), findsOneWidget);
    expect(authService.isAuthenticated, isFalse);
  });

  testWidgets('ProfilePage reports when persisted session deletion fails', (
    tester,
  ) async {
    final origin = Uri.parse('http://localhost:8000');
    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/auth/csrf/') {
        return http.Response('{"csrf_token":"csrf"}', 200);
      }
      if (request.url.path == '/api/auth/login/') {
        return http.Response(
          jsonEncode({
            'profile': {
              'user': {
                'id': 1,
                'username': 'storage_user',
                'email': 'storage@example.com',
              },
              'role': 'consumer',
            },
          }),
          200,
        );
      }
      if (request.url.path == '/api/auth/logout/') {
        return http.Response('{"detail":"Logout berhasil"}', 200);
      }
      return http.Response('{}', 404);
    });
    final authService = AuthService(
      apiClient: ApiClient(
        baseUrl: origin.toString(),
        client: mockClient,
        cookieStore: _FailingDeleteSessionCookieStore(),
      ),
    );
    await authService.login(username: 'storage_user', password: 'password');

    await tester.pumpWidget(
      MaterialApp(
        home: ProfilePage(role: UserRole.consumer, authService: authService),
      ),
    );
    await tester.ensureVisible(find.text('Keluar'));
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Keluar'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(WelcomePage), findsOneWidget);
    expect(authService.isAuthenticated, isFalse);
    expect(find.textContaining('sesi tersimpan gagal dihapus'), findsOneWidget);
  });

  testWidgets(
    'ProfilePage reports successful browser-managed logout accurately',
    (tester) async {
      await _runBrowserManagedLogout(
        tester,
        serverStatus: 200,
        expectedMessage:
            'Logout berhasil. Cookie HttpOnly dikelola oleh browser.',
      );
      expect(find.textContaining('dihapus Flutter'), findsNothing);
    },
  );

  testWidgets(
    'ProfilePage reports unconfirmed browser cookie cleanup on failure',
    (tester) async {
      await _runBrowserManagedLogout(
        tester,
        serverStatus: 503,
        expectedMessage: 'Server logout gagal; cookie HttpOnly dikelola browser dan belum dikonfirmasi terhapus.',
      );
    },
  );

  const logoutOutcomes = [
    (
      serverStatus: 200,
      cleanup: SessionCookieCleanupStatus.cleared,
      failCleanup: false,
      message: 'Logout berhasil. Sesi lokal dihapus dari perangkat.',
    ),
    (
      serverStatus: 503,
      cleanup: SessionCookieCleanupStatus.cleared,
      failCleanup: false,
      message: 'Sesi lokal dihapus, tetapi server belum mengonfirmasi logout.',
    ),
    (
      serverStatus: 200,
      cleanup: SessionCookieCleanupStatus.cleared,
      failCleanup: true,
      message: 'Server logout berhasil, tetapi sesi tersimpan gagal dihapus dari perangkat.',
    ),
    (
      serverStatus: 503,
      cleanup: SessionCookieCleanupStatus.cleared,
      failCleanup: true,
      message: 'Server logout dan penghapusan sesi tersimpan gagal; sesi mungkin pulih saat aplikasi dibuka lagi.',
    ),
    (
      serverStatus: 200,
      cleanup: SessionCookieCleanupStatus.browserManaged,
      failCleanup: false,
      message: 'Logout berhasil. Cookie HttpOnly dikelola oleh browser.',
    ),
    (
      serverStatus: 503,
      cleanup: SessionCookieCleanupStatus.browserManaged,
      failCleanup: false,
      message: 'Server logout gagal; cookie HttpOnly dikelola browser dan belum dikonfirmasi terhapus.',
    ),
  ];

  for (final pageName in [
    'AdminProfilePage',
    'AdminOverviewPage',
    'AdminDashboardPage',
    'CourierPendingPage',
    'ConsumerProfilePage',
  ]) {
    testWidgets('$pageName reports each LogoutResult accurately', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final outcome in logoutOutcomes) {
        final apiClient = _LogoutScenarioApiClient(
          logoutStatusCode: outcome.serverStatus,
          cookieCleanupStatus: outcome.cleanup,
          failCookieCleanup: outcome.failCleanup,
        );
        final authService = AuthService(apiClient: apiClient);
        await authService.login(
          username: 'logout_test_user',
          password: 'secret',
        );
        expect(authService.isAuthenticated, isTrue);

        await tester.pumpWidget(
          MaterialApp(home: _logoutPageFor(pageName, authService)),
        );
        if (pageName == 'AdminDashboardPage' ||
            pageName == 'AdminOverviewPage' ||
            pageName == 'AdminProfilePage') {
          // These dashboards include continuously floating decorative icons.
          await tester.pump(const Duration(milliseconds: 500));
        } else {
          await tester.pumpAndSettle();
        }
        await _tapLogoutOnPage(tester, pageName);

        expect(authService.currentUser, isNull);
        expect(authService.isAuthenticated, isFalse);
        expect(find.text(outcome.message), findsOneWidget);
        final destination =
            pageName == 'AdminOverviewPage' ||
                pageName == 'AdminDashboardPage'
            ? find.byType(LoginPage)
            : find.byType(WelcomePage);
        for (var frame = 0;
            frame < 20 && destination.evaluate().isEmpty;
            frame++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(destination, findsOneWidget);
        if (outcome.message !=
            'Logout berhasil. Sesi lokal dihapus dari perangkat.') {
          expect(
            find.text('Logout berhasil. Sesi lokal dihapus dari perangkat.'),
            findsNothing,
          );
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        apiClient.close();
      }
    });
  }

  testWidgets(
    'WelcomePage restores session on startup and navigates to RoleNavigationPage',
    (tester) async {
      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/auth/profile/') {
          return http.Response(
            jsonEncode({
              'user': {
                'id': 3,
                'username': 'restored_courier',
                'email': 'c@example.com',
                'first_name': 'Budi',
              },
              'role': 'courier',
              'courier_profile': {
                'plate_number': 'B 9999 KZT',
                'vehicle_type': 'motor_box',
                'is_approved': true,
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not found', 404);
      });

      final authService = AuthService(apiClient: ApiClient(client: mockClient));

      await tester.pumpWidget(
        MaterialApp(home: WelcomePage(authService: authService)),
      );
      // CourierDashboardPage contains a continuously animated greeting, so
      // pump through the session check and route transition without waiting
      // for every animation in the destination page to stop.
      for (var frame = 0;
          frame < 20 && find.byType(RoleNavigationPage).evaluate().isEmpty;
          frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(WelcomePage), findsNothing);
      expect(find.byType(RoleNavigationPage), findsOneWidget);
      expect(find.text('Halo, Budi'), findsOneWidget);
      expect(find.text('Kurir GreenLoop'), findsOneWidget);
    },
  );

  testWidgets(
    'WelcomePage remains on WelcomePage when session check is 401/403',
    (tester) async {
      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/auth/profile/') {
          return http.Response(
            jsonEncode({
              'detail': 'Authentication credentials were not provided.',
            }),
            403,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not found', 404);
      });

      final authService = AuthService(apiClient: ApiClient(client: mockClient));

      await tester.pumpWidget(
        MaterialApp(home: WelcomePage(authService: authService)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(WelcomePage), findsOneWidget);
      expect(find.byType(RoleNavigationPage), findsNothing);
    },
  );

  testWidgets(
    'WelcomePage remains on WelcomePage on network error without crashing',
    (tester) async {
      final mockClient = MockClient((request) async {
        throw http.ClientException('Failed to connect to host');
      });

      final authService = AuthService(apiClient: ApiClient(client: mockClient));

      await tester.pumpWidget(
        MaterialApp(home: WelcomePage(authService: authService)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(WelcomePage), findsOneWidget);
      expect(find.byType(RoleNavigationPage), findsNothing);
    },
  );

  testWidgets('WelcomePage explains when expired cookie could not be deleted', (
    tester,
  ) async {
    final origin = Uri.parse('http://localhost:8000');
    final client = MockClient((request) async {
      if (request.url.path == '/api/auth/profile/') {
        return http.Response('{"detail":"Not authenticated."}', 401);
      }
      return http.Response('{}', 404);
    });
    final authService = AuthService(
      apiClient: ApiClient(
        baseUrl: origin.toString(),
        client: client,
        cookieStore: _FailingDeleteSessionCookieStore(),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(home: WelcomePage(authService: authService)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(WelcomePage), findsOneWidget);
    expect(
      find.textContaining(
        'Sesi lama mungkin masih tersimpan di perangkat. Coba periksa lagi atau masuk kembali.',
      ),
      findsOneWidget,
    );
    expect(find.text('Coba lagi'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
  });

  testWidgets('WelcomePage retry performs fresh sequential session checks', (
    tester,
  ) async {
    var profileRequests = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/api/auth/profile/') {
        profileRequests++;
        if (profileRequests == 1) {
          return http.Response('{"detail":"Not authenticated."}', 401);
        }
        if (profileRequests == 2) {
          return http.Response('{"detail":"Unavailable"}', 503);
        }
        return http.Response(
          jsonEncode({
            'user': {
              'id': 33,
              'username': 'retried_session',
              'email': 'retry@example.com',
            },
            'role': 'consumer',
          }),
          200,
        );
      }
      return http.Response('{}', 404);
    });
    final authService = AuthService(
      apiClient: ApiClient(
        baseUrl: 'http://localhost:8000',
        client: client,
        cookieStore: _FailingDeleteSessionCookieStore(),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(home: WelcomePage(authService: authService)),
    );
    await tester.pumpAndSettle();
    expect(profileRequests, 1);
    expect(
      find.textContaining('Sesi lama mungkin masih tersimpan'),
      findsOneWidget,
    );

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(profileRequests, 2);
    expect(find.textContaining('Sesi belum dapat diperiksa'), findsOneWidget);

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(profileRequests, 3);
    expect(find.byType(RoleNavigationPage), findsOneWidget);
    expect(authService.currentUser?.user.username, 'retried_session');
  });

  testWidgets(
    'closed login page does not navigate when delayed bootstrap completes',
    (tester) async {
      final delayedBootstrap = Completer<http.Response>();
      final bootstrapStarted = Completer<void>();
      var csrfRequests = 0;
      var loginRequests = 0;
      var profileRequests = 0;
      final client = MockClient((request) async {
        if (request.url.path == '/api/auth/csrf/') {
          csrfRequests++;
          if (csrfRequests == 2) {
            return http.Response('{"detail":"Unavailable"}', 503);
          }
          if (csrfRequests == 3) {
            bootstrapStarted.complete();
            return delayedBootstrap.future;
          }
          return http.Response('{"csrf_token":"csrf"}', 200);
        }
        if (request.url.path == '/api/auth/login/') {
          loginRequests++;
          return http.Response(
            jsonEncode({
              'profile': {
                'user': {
                  'id': 44,
                  'username': 'left_page',
                  'email': 'left@example.com',
                },
                'role': 'consumer',
              },
            }),
            200,
          );
        }
        if (request.url.path == '/api/auth/profile/') {
          profileRequests++;
          return http.Response(
            jsonEncode({
              'user': {
                'id': 44,
                'username': 'left_page',
                'email': 'left@example.com',
              },
              'role': 'consumer',
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });
      final authService = AuthService(apiClient: ApiClient(client: client));

      await tester.pumpWidget(
        MaterialApp(home: LoginPage(authService: authService)),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('login-email')));
      await tester.enterText(find.byKey(const Key('login-email')), 'left_page');
      await tester.ensureVisible(find.byKey(const Key('login-password')));
      await tester.enterText(find.byKey(const Key('login-password')), 'secret');
      final loginSubmit = find.descendant(
        of: find.byType(LoginPage),
        matching: find.widgetWithText(GreenLoopButton, 'Masuk'),
      );
      tester.widget<GreenLoopButton>(loginSubmit).onPressed!.call();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('login-retry-session-bootstrap')),
        findsOneWidget,
      );

      tester
          .widget<TextButton>(
            find.byKey(const Key('login-retry-session-bootstrap')),
          )
          .onPressed!
          .call();
      await bootstrapStarted.future;
      await tester.pump();
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: Text('Background screen'))),
      );
      await tester.pumpAndSettle();
      expect(find.text('Background screen'), findsOneWidget);
      expect(find.byType(RoleNavigationPage), findsNothing);

      delayedBootstrap.complete(
        http.Response('{"csrf_token":"retry-csrf"}', 200),
      );
      await tester.pumpAndSettle();
      expect(find.text('Background screen'), findsOneWidget);
      expect(find.byType(RoleNavigationPage), findsNothing);
      expect(loginRequests, 1);
      expect(authService.currentUser?.user.username, 'left_page');

      final restored = await authService.checkSession(force: true);
      expect(restored.status, SessionCheckStatus.authenticated);
      expect(restored.profile?.user.username, 'left_page');
      expect(profileRequests, 1);
      expect(loginRequests, 1);
    },
  );
}
