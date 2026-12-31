import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/features/auth/data/auth_models.dart';
import 'package:greenloop_mobile/features/auth/presentation/auth_pages.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:greenloop_mobile/features/courier/data/courier_service.dart';
import 'package:greenloop_mobile/features/courier/presentation/courier_page.dart';
import 'package:greenloop_mobile/features/mitra/data/mitra_pickup_service.dart';
import 'package:greenloop_mobile/features/mitra/presentation/mitra_edit_pickup_page.dart';
import 'package:greenloop_mobile/features/mitra/presentation/mitra_faq_page.dart';
import 'package:greenloop_mobile/features/mitra/presentation/mitra_pickup_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'courier_test_support.dart';
import 'test_helpers.dart';

/// Server rute dengan satu pickup yang sudah dimulai; GPS tidak tersedia di tes.
AuthService _courierAuth({
  required bool demo,
  bool empty = false,
  String status = 'active',
  List<http.Request>? requests,
}) {
  final plan = jsonDecode(jsonEncode(testCourierPlanJson)) as Map<String, dynamic>;
  plan['directions'] = const <Map<String, dynamic>>[];
  final stop = (plan['stops'] as List).first as Map<String, dynamic>;
  stop['status'] = status;
  stop['isDemo'] = demo;
  plan['demoMode'] = demo;
  if (demo) plan['boundary'] = const <List<double>>[];
  return AuthService(
    apiClient: ApiClient(
      client: MockClient((request) async {
        requests?.add(request);
        // Rute kosong sampai kurir mengambil penjemputan demo.
        final taken = request.url.path.endsWith('/demo/take/');
        final body = empty && !taken
            ? {...plan, 'stops': const <Object>[], 'targetId': null}
            : plan;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({'ok': true, 'csrf_token': 'token', 'plan': body}),
          ),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    ),
  );
}

const _demoFinish = 'Selesaikan Penjemputan (Mode Demo)';

FilledButton _finishButton(
  WidgetTester tester, [
  String label = 'Selesai Pikap',
]) => tester.widget<FilledButton>(
  find.ancestor(
    of: find.text(label),
    matching: find.bySubtype<FilledButton>(),
  ),
);

Future<void> _openRoute(WidgetTester tester, AuthService auth) async {
  tester.view.physicalSize = const Size(1000, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: CourierDashboardPage(
        authService: auth,
        mode: CourierPageMode.route,
      ),
    ),
  );
  await pumpFrames(tester, count: 12);
}

void main() {
  test('penanda demo dibaca dari server dan mati bila tidak dikirim', () {
    final json = {
      'user': {'id': 1, 'username': 'mitra02'},
      'role': 'mitra',
    };
    expect(UserProfile.fromJson(json).isDemo, isFalse);
    expect(UserProfile.fromJson({...json, 'is_demo': true}).isDemo, isTrue);
    expect(CourierStop.fromJson(const {'id': 1}).isDemo, isFalse);
  });

  testWidgets('pickup biasa tetap terkunci tanpa verifikasi lokasi', (
    tester,
  ) async {
    await _openRoute(tester, _courierAuth(demo: false));
    expect(_finishButton(tester).onPressed, isNull);
  });

  testWidgets('pickup demo bisa diselesaikan tanpa GPS', (tester) async {
    final requests = <http.Request>[];
    await _openRoute(tester, _courierAuth(demo: true, requests: requests));
    expect(find.textContaining('Mode demo:'), findsOneWidget);
    expect(find.textContaining('Lokasi kurir harus berada'), findsNothing);

    // Berat sudah terisi dari estimasi, jadi cukup satu ketukan.
    final weight = tester.widget<TextField>(find.byType(TextField));
    expect(weight.controller!.text, isNotEmpty);
    await tester.enterText(find.byType(TextField), '9,5');
    await pumpFrames(tester);
    expect(find.text('= 47 Waste Points untuk mitra'), findsOneWidget);
    _finishButton(tester, _demoFinish).onPressed!();
    await pumpFrames(tester, count: 12);

    final finish = requests.singleWhere((r) => r.url.path.endsWith('/finish/'));
    expect(finish.bodyFields, {'weight_kg': '9.5'});
  });

  testWidgets('kurir dengan rute kosong bisa mengambil penjemputan demo', (
    tester,
  ) async {
    final requests = <http.Request>[];
    await _openRoute(
      tester,
      _courierAuth(demo: true, empty: true, status: 'pending', requests: requests),
    );
    expect(find.text('Rute belum tersedia'), findsOneWidget);

    await tester.tap(find.text('Ambil Penjemputan (Mode Demo)'));
    await pumpFrames(tester, count: 12);

    expect(
      requests.where((r) => r.url.path == '/api/courier/route/demo/take/'),
      hasLength(1),
    );
    expect(find.text('Rute belum tersedia'), findsNothing);
    expect(find.text(_demoFinish), findsOneWidget);
  });

  testWidgets('ambil penjemputan bertanya dulu saat masih ada tugas', (
    tester,
  ) async {
    final requests = <http.Request>[];
    await _openRoute(tester, _courierAuth(demo: true, requests: requests));
    Iterable<http.Request> taken() =>
        requests.where((r) => r.url.path.endsWith('/demo/take/'));

    await tester.tap(find.text('Ambil Penjemputan (Mode Demo)'));
    await pumpFrames(tester);
    await tester.tap(find.text('Batal'));
    await pumpFrames(tester);
    expect(taken(), isEmpty);

    await tester.tap(find.text('Ambil Penjemputan (Mode Demo)'));
    await pumpFrames(tester);
    await tester.tap(find.text('Ambil'));
    await pumpFrames(tester);
    expect(taken(), hasLength(1));
  });

  testWidgets('tombol ambil penjemputan tidak ada di luar mode demo', (
    tester,
  ) async {
    await _openRoute(tester, _courierAuth(demo: false, empty: true));
    expect(find.text('Ambil Penjemputan (Mode Demo)'), findsNothing);
  });

  testWidgets('FAQ mengikuti mode demo', (tester) async {
    for (final demo in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(home: MitraFaqPage(key: ValueKey(demo), isDemo: demo)),
      );
      await tester.pump();
      expect(
        find.text('Mengapa lokasi di luar Kota Depok tidak bisa dipilih?'),
        demo ? findsNothing : findsOneWidget,
      );
      expect(
        find.text('Apakah lokasi di luar Kota Depok bisa dipilih?'),
        demo ? findsOneWidget : findsNothing,
      );
    }
  });

  testWidgets('daftar mitra di luar Depok mengirim wilayah yang diketik', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: RegisterPage(
          authService: _courierAuth(demo: true),
          initialRole: PublicRegistrationRole.mitra,
        ),
      ),
    );
    await pumpFrames(tester);
    expect(find.byKey(const Key('register-provinsi')), findsNothing);

    await tester.enterText(find.byKey(const Key('register-kota')), 'Bandung');
    await pumpFrames(tester);
    expect(find.byKey(const Key('register-provinsi')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('register-kecamatan')), 'Coblong');
    expect(find.text('Coblong'), findsWidgets);
  });

  testWidgets('slot yang sudah lewat hanya terbuka selama mode demo', (
    tester,
  ) async {
    // Tanggal kemarin membuat semua slot sudah lewat, jam berapa pun tes berjalan.
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    for (final demo in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          home: MitraEditPickupPage(
            key: ValueKey(demo),
            isDemo: demo,
            service: MitraPickupService(_courierAuth(demo: demo)),
            item: MitraPickupItem(
              id: 1,
              wasteType: 'MIXED_ORGANIC',
              wasteTypeLabel: 'Organik Campuran',
              estimatedWeight: 10,
              pickupDate: yesterday,
              timeSlot: '08:00 - 10:00 WIB',
              vehicle: 'Motor Box',
              status: 'PENDING',
              statusLabel: 'Menunggu',
            ),
          ),
        ),
      );
      await pumpFrames(tester);
      final slot = tester.widget<InkWell>(
        find
            .ancestor(
              of: find.text('10.00–12.00'),
              matching: find.byType(InkWell),
            )
            .first,
      );
      expect(slot.onTap != null, demo);
    }
  });

  testWidgets('tanggal penjemputan bisa dipilih sampai setahun ke depan', (
    tester,
  ) async {
    final auth = _courierAuth(demo: true);
    final pages = <Widget>[
      MitraPickupPage(authService: auth),
      MitraEditPickupPage(
        isDemo: true,
        service: MitraPickupService(auth),
        item: MitraPickupItem(
          id: 1,
          wasteType: 'MIXED_ORGANIC',
          wasteTypeLabel: 'Organik Campuran',
          estimatedWeight: 10,
          pickupDate: DateTime.now(),
          timeSlot: '08:00 - 10:00 WIB',
          vehicle: 'Motor Box',
          status: 'PENDING',
          statusLabel: 'Menunggu',
        ),
      ),
    ];
    for (final page in pages) {
      await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: page));
      await pumpFrames(tester);
      await tester.tap(find.byIcon(Icons.calendar_month_outlined).first);
      await pumpFrames(tester);
      final picker = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(
        picker.lastDate.difference(picker.firstDate).inDays,
        greaterThanOrEqualTo(364),
      );
    }
  });
}
