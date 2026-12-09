import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/core/widgets/gl_components.dart';
import 'package:greenloop_mobile/features/auth/presentation/auth_pages.dart';
import 'package:greenloop_mobile/features/auth/presentation/courier_pending_page.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:greenloop_mobile/features/consumer/presentation/consumer_profile_page.dart';
import 'package:greenloop_mobile/features/courier/data/courier_service.dart';
import 'package:greenloop_mobile/features/courier/presentation/courier_page.dart';
import 'package:greenloop_mobile/features/courier/presentation/courier_secondary_pages.dart';
import 'package:greenloop_mobile/features/home/presentation/role_navigation_page.dart';
import 'package:greenloop_mobile/features/impact/data/live_impact_service.dart';
import 'package:greenloop_mobile/features/impact/presentation/live_impact_dashboard.dart';
import 'package:greenloop_mobile/features/mitra/presentation/mitra_edit_profile_page.dart';
import 'package:greenloop_mobile/features/profile/presentation/profile_pages.dart';
import 'package:greenloop_mobile/shared/theme/greenloop_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'test_helpers.dart';

void _phoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  group('Feature 1: Consumer & Mitra Profile Edit', () {
    testWidgets(
      'Consumer can open EditProfilePage, submit PATCH with CSRF, and see updated profile',
      (tester) async {
        _phoneSize(tester);
        Map<String, dynamic>? sentPatch;
        String? sentCsrf;

        final mockClient = MockClient((request) async {
          if (request.url.path == '/api/auth/csrf/') {
            return http.Response(
              jsonEncode({'csrf_token': 'csrf-consumer-1'}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/auth/login/') {
            return http.Response(
              jsonEncode({
                'detail': 'Login berhasil.',
                'csrf_token': 'csrf-consumer-2',
                'profile': {
                  'user': {
                    'id': 11,
                    'username': 'nadia_old',
                    'email': 'nadia_old@example.com',
                    'first_name': 'Nadia',
                    'last_name': 'Putri',
                  },
                  'role': 'consumer',
                  'mitra_profile': null,
                  'courier_profile': null,
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/auth/profile/' &&
              request.method == 'PATCH') {
            sentCsrf = request.headers['X-CSRFToken'];
            sentPatch = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'user': {
                  'id': 11,
                  'username': 'nadia_new',
                  'email': 'nadia_new@example.com',
                  'first_name': 'Nadia',
                  'last_name': 'Updated',
                },
                'role': 'consumer',
                'mitra_profile': null,
                'courier_profile': null,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not found', 404);
        });

        final authService = AuthService(
          apiClient: ApiClient(client: mockClient),
        );
        await authService.login(username: 'nadia_old', password: 'secret');

        await tester.pumpWidget(
          MaterialApp(
            theme: GreenLoopTheme.light,
            home: Scaffold(body: ConsumerProfilePage(authService: authService)),
          ),
        );

        expect(find.text('nadia_old'), findsOneWidget);
        await tester.tap(find.byKey(const Key('consumer-edit-profile-button')));
        await pumpFrames(tester);

        expect(find.byType(EditProfilePage), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Username'),
          'nadia_new',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nama belakang'),
          'Updated',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'nadia_new@example.com',
        );

        await tester.tap(find.text('Simpan perubahan'));
        await pumpFrames(tester);

        expect(sentCsrf, 'csrf-consumer-1');
        expect(sentPatch, {
          'username': 'nadia_new',
          'first_name': 'Nadia',
          'last_name': 'Updated',
          'email': 'nadia_new@example.com',
        });
        expect(find.byType(EditProfilePage), findsNothing);
        expect(find.text('nadia_new'), findsOneWidget);
        expect(find.text('Nadia Updated'), findsOneWidget);
        expect(find.text('nadia_new@example.com'), findsWidgets);
      },
    );

    testWidgets(
      'Mitra with location_locked=true cannot edit location and PATCH omits locked address/coordinates',
      (tester) async {
        _phoneSize(tester);
        Map<String, dynamic>? sentPatch;

        final mockClient = MockClient((request) async {
          if (request.url.path == '/api/auth/csrf/') {
            return http.Response(
              jsonEncode({'csrf_token': 'csrf-mitra-1'}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/auth/login/') {
            return http.Response(
              jsonEncode({
                'detail': 'Login berhasil.',
                'csrf_token': 'csrf-mitra-2',
                'profile': {
                  'user': {
                    'id': 21,
                    'username': 'kopi_depok',
                    'email': 'kopi@example.com',
                    'first_name': 'Budi',
                    'last_name': '',
                  },
                  'role': 'mitra',
                  'mitra_profile': {
                    'business_name': 'Kopi Lama',
                    'business_type': 'Kafe / Coffee Shop',
                    'pic_name': 'Budi',
                    'phone_number': '08123456789',
                    'operational_hours': '08.00-20.00 WIB',
                    'provinsi': 'Jawa Barat',
                    'kota': 'Depok',
                    'kecamatan': 'Beji',
                    'kelurahan': 'Pondok Cina',
                    'address_detail': 'Jl. Margonda No. 1',
                    'latitude': -6.37,
                    'longitude': 106.83,
                    'location_locked': true,
                    'courier_notes': 'Pintu belakang',
                  },
                  'courier_profile': null,
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/auth/profile/' &&
              request.method == 'PATCH') {
            sentPatch = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'user': {
                  'id': 21,
                  'username': 'kopi_depok',
                  'email': 'kopi@example.com',
                  'first_name': 'Budi',
                  'last_name': '',
                },
                'role': 'mitra',
                'mitra_profile': {
                  'business_name': 'Kopi Baru',
                  'business_type': 'Kafe / Coffee Shop',
                  'pic_name': 'Budi',
                  'phone_number': '08123456789',
                  'operational_hours': '08.00-20.00 WIB',
                  'provinsi': 'Jawa Barat',
                  'kota': 'Depok',
                  'kecamatan': 'Beji',
                  'kelurahan': 'Pondok Cina',
                  'address_detail': 'Jl. Margonda No. 1',
                  'latitude': -6.37,
                  'longitude': 106.83,
                  'location_locked': true,
                  'courier_notes': 'Pintu belakang',
                },
                'courier_profile': null,
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not found', 404);
        });

        final authService = AuthService(
          apiClient: ApiClient(client: mockClient),
        );
        await authService.login(username: 'kopi_depok', password: 'secret');

        await tester.pumpWidget(
          MaterialApp(
            theme: GreenLoopTheme.light,
            home: MitraEditProfilePage(authService: authService),
          ),
        );
        await tester.pump();

        expect(find.text('Lokasi terkunci'), findsOneWidget);
        expect(find.text('Ubah titik'), findsNothing);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nama usaha'),
          'Kopi Baru',
        );
        await tester.tap(find.text('Simpan Perubahan'));
        await pumpFrames(tester);

        expect(sentPatch, isNotNull);
        expect(sentPatch!['business_name'], 'Kopi Baru');
        expect(sentPatch!.containsKey('latitude'), isFalse);
        expect(sentPatch!.containsKey('longitude'), isFalse);
        expect(sentPatch!.containsKey('location_locked'), isFalse);
        expect(sentPatch!.containsKey('address_detail'), isFalse);
        expect(
          authService.currentUser?.mitraProfile?.businessName,
          'Kopi Baru',
        );
      },
    );
  });

  group('Feature 2: Courier Approval & Access Control', () {
    testWidgets(
      'Pending courier stays on CourierPendingPage and moves to Courier shell after backend approval',
      (tester) async {
        _phoneSize(tester);
        var approvedOnBackend = false;

        final mockClient = MockClient((request) async {
          if (request.url.path == '/api/auth/csrf/') {
            return http.Response(
              jsonEncode({'csrf_token': 'csrf-c-1'}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/auth/login/' ||
              request.url.path == '/api/auth/profile/') {
            final profilePayload = {
              'user': {
                'id': 31,
                'username': 'kurir_pnd',
                'email': 'kurir@example.com',
                'first_name': 'Raka',
                'last_name': '',
              },
              'role': 'courier',
              'mitra_profile': null,
              'courier_profile': {
                'plate_number': 'B 1234 KZT',
                'vehicle_type': 'motor_box',
                'is_approved': approvedOnBackend,
                'is_on_duty': false,
              },
            };
            return http.Response(
              jsonEncode(
                request.url.path == '/api/auth/login/'
                    ? {
                        'detail': 'Login berhasil.',
                        'csrf_token': 'csrf-c-2',
                        'profile': profilePayload,
                      }
                    : profilePayload,
              ),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/courier/route/data/' ||
              request.url.path == '/api/courier/dashboard/') {
            if (!approvedOnBackend) {
              return http.Response(
                jsonEncode({'detail': 'Akun kurir belum disetujui admin.'}),
                403,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response(
              jsonEncode({
                'ok': true,
                'courier': {
                  'plateNumber': 'B 1234 KZT',
                  'vehicleType': 'motor_box',
                  'isApproved': true,
                  'isOnDuty': false,
                },
                'stops': const [],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not found', 404);
        });

        final authService = AuthService(
          apiClient: ApiClient(client: mockClient),
        );
        final profile = await authService.login(
          username: 'kurir_pnd',
          password: 'secret',
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: GreenLoopTheme.light,
            home: RoleNavigationPage(
              role: profile.role,
              authService: authService,
            ),
          ),
        );
        await pumpFrames(tester);

        expect(find.byType(CourierPendingPage), findsOneWidget);
        expect(find.byType(GLTabBar), findsNothing);

        // Still pending on backend -> stays on CourierPendingPage.
        await tester.ensureVisible(find.text('Cek Status Persetujuan'));
        await tester.tap(find.text('Cek Status Persetujuan'));
        await pumpFrames(tester);
        expect(find.byType(CourierPendingPage), findsOneWidget);
        expect(
          find.text('Akun kurir masih menunggu persetujuan admin.'),
          findsWidgets,
        );

        // Admin approves on backend -> refresh transitions to operational shell.
        approvedOnBackend = true;
        await tester.ensureVisible(find.text('Cek Status Persetujuan'));
        await tester.tap(find.text('Cek Status Persetujuan'));
        await pumpFrames(tester);

        expect(find.byType(CourierPendingPage), findsNothing);
        expect(find.byType(GLTabBar), findsOneWidget);
        expect(find.text('Rute'), findsOneWidget);
      },
    );

    testWidgets(
      'Courier operational screens display friendly 403 error message without crashing',
      (tester) async {
        _phoneSize(tester);
        final mockClient = MockClient((request) async {
          if (request.url.path == '/api/courier/history/') {
            return http.Response(
              jsonEncode({'detail': 'Akun kurir belum disetujui admin.'}),
              403,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/courier/route/data/') {
            return http.Response(
              jsonEncode({'detail': 'Akun kurir belum disetujui admin.'}),
              403,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not found', 404);
        });

        final service = CourierService(ApiClient(client: mockClient), null);

        await tester.pumpWidget(
          MaterialApp(
            theme: GreenLoopTheme.light,
            home: CourierHistoryPage(service: service),
          ),
        );
        await pumpFrames(tester);

        expect(find.text('Akun kurir belum disetujui admin.'), findsWidgets);
        expect(find.text('Coba lagi'), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            theme: GreenLoopTheme.light,
            home: CourierDashboardPage(
              authService: AuthService(
                apiClient: ApiClient(client: mockClient),
              ),
            ),
          ),
        );
        await pumpFrames(tester);

        expect(find.text('Akun kurir belum disetujui admin.'), findsWidgets);
      },
    );

    testWidgets(
      'Courier route 403 refreshes profile once and preserves route error when refresh fails',
      (tester) async {
        _phoneSize(tester);
        final requestCounts = <String, int>{};
        final mockClient = MockClient((request) async {
          final path = request.url.path;
          requestCounts.update(path, (count) => count + 1, ifAbsent: () => 1);

          if (path == '/api/courier/route/data/') {
            return http.Response(
              jsonEncode({'detail': 'Akun kurir belum disetujui admin.'}),
              403,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path == '/api/auth/profile/') {
            return http.Response(
              jsonEncode({'detail': 'Pembaruan profil gagal.'}),
              503,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not found', 404);
        });
        final authService = AuthService(
          apiClient: ApiClient(client: mockClient),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: GreenLoopTheme.light,
            home: CourierDashboardPage(
              authService: authService,
              mode: CourierPageMode.route,
            ),
          ),
        );
        await pumpFrames(tester);

        expect(requestCounts['/api/courier/route/data/'], 1);
        expect(requestCounts['/api/auth/profile/'], 1);
        expect(find.text('Akun kurir belum disetujui admin.'), findsOneWidget);
        expect(find.text('Pembaruan profil gagal.'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        authService.dispose();
      },
    );
  });

  group('Feature 3: Live Impact Dashboard', () {
    testWidgets(
      'LiveImpactDashboard handles empty, error+retry, and populated states',
      (tester) async {
        _phoneSize(tester);
        var mode = 'error';

        final mockClient = MockClient((request) async {
          if (request.url.path == '/api/impact/') {
            if (mode == 'error') {
              return http.Response(
                jsonEncode({'detail': 'Layanan statistik sementara gangguan.'}),
                503,
                headers: {'content-type': 'application/json'},
              );
            }
            if (mode == 'empty') {
              return http.Response(
                jsonEncode({
                  'total_waste_kg': 0.0,
                  'carbon_reduction_kg': 0.0,
                  'partner_count': 0,
                  'completed_pickups': 0,
                  'points_per_kg': 5,
                  'monthly': [
                    {
                      'label': 'Jul',
                      'year': 2026,
                      'month': 7,
                      'kg': 0,
                      'percent': 0,
                    },
                    {
                      'label': 'Agu',
                      'year': 2026,
                      'month': 8,
                      'kg': 0,
                      'percent': 0,
                    },
                    {
                      'label': 'Sep',
                      'year': 2026,
                      'month': 9,
                      'kg': 0,
                      'percent': 0,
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
                      'kg': 0,
                      'percent': 0,
                    },
                  ],
                }),
                200,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response(
              jsonEncode({
                'total_waste_kg': 45.5,
                'carbon_reduction_kg': 22.8,
                'partner_count': 4,
                'completed_pickups': 7,
                'points_per_kg': 5,
                'monthly': [
                  {
                    'label': 'Jul',
                    'year': 2026,
                    'month': 7,
                    'kg': 0,
                    'percent': 0,
                  },
                  {
                    'label': 'Agu',
                    'year': 2026,
                    'month': 8,
                    'kg': 0,
                    'percent': 0,
                  },
                  {
                    'label': 'Sep',
                    'year': 2026,
                    'month': 9,
                    'kg': 0,
                    'percent': 0,
                  },
                  {
                    'label': 'Okt',
                    'year': 2026,
                    'month': 10,
                    'kg': 15.5,
                    'percent': 52,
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
                    'kg': 30,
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

        final service = LiveImpactService(
          apiClient: ApiClient(client: mockClient),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: GreenLoopTheme.light,
            home: Scaffold(body: LiveImpactDashboard(service: service)),
          ),
        );
        await pumpFrames(tester);

        // Error state + retry button
        expect(
          find.text('Layanan statistik sementara gangguan.'),
          findsOneWidget,
        );
        expect(find.text('Coba Lagi'), findsOneWidget);

        // Retry -> empty state
        mode = 'empty';
        await tester.tap(find.text('Coba Lagi'));
        await pumpFrames(tester);

        expect(
          find.textContaining('Belum ada data penjemputan selesai'),
          findsOneWidget,
        );
        expect(find.text('0 kg'), findsOneWidget);

        // Refresh -> populated state
        mode = 'populated';
        await tester.tap(find.byTooltip('Muat ulang Live Impact'));
        await pumpFrames(tester);

        expect(find.text('45,5 kg'), findsOneWidget);
        expect(find.text('22,8 kg CO₂e'), findsOneWidget);
        expect(find.text('4'), findsOneWidget);
        expect(find.text('7'), findsOneWidget);
        expect(find.text('+5 / kg'), findsOneWidget);
        expect(find.text('15,5'), findsOneWidget);
        expect(find.text('30'), findsOneWidget);
      },
    );

    testWidgets(
      'WelcomePage loads real impact metrics instead of hardcoded dummy numbers',
      (tester) async {
        _phoneSize(tester);
        final mockClient = MockClient((request) async {
          if (request.url.path == '/api/impact/') {
            return http.Response(
              jsonEncode({
                'total_waste_kg': 320.0,
                'carbon_reduction_kg': 160.0,
                'partner_count': 6,
                'completed_pickups': 14,
                'points_per_kg': 5,
                'monthly': const [],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('Not found', 404);
        });
        final authService = AuthService(
          apiClient: ApiClient(client: mockClient),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: GreenLoopTheme.light,
            home: WelcomePage(authService: authService, skipSessionCheck: true),
          ),
        );
        await pumpFrames(tester);

        expect(find.text('320 kg'), findsOneWidget);
        expect(find.text('6'), findsOneWidget);
        expect(find.text('160 kg'), findsOneWidget);
        expect(find.text('12.480 kg'), findsNothing);
      },
    );
  });
}
