import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/features/auth/presentation/courier_pending_page.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:greenloop_mobile/features/consumer/presentation/consumer_profile_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'test_helpers.dart';

Future<AuthService> _authWith(String role, {String? dateJoined}) async {
  final auth = AuthService(
    apiClient: ApiClient(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'user': {
              'id': 1,
              'username': 'pengguna_uji',
              'email': 'uji@example.com',
              'date_joined': ?dateJoined,
            },
            'role': role,
          }),
          200,
        ),
      ),
    ),
  );
  await auth.fetchProfile();
  return auth;
}

void main() {
  // Tengah hari UTC, agar tanggal lokal sama di zona waktu Indonesia.
  const joined = '2026-10-05T12:00:00Z';

  testWidgets('profil konsumen menampilkan tanggal bergabung dari backend', (
    tester,
  ) async {
    final auth = await _authWith('consumer', dateJoined: joined);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConsumerProfilePage(
            authService: auth,
          ),
        ),
      ),
    );
    await pumpFrames(tester);

    expect(find.text('Bergabung'), findsOneWidget);
    expect(find.text('5 Okt 2026'), findsOneWidget);
  });

  testWidgets('profil konsumen tanpa tanggal tidak menampilkan tanggal contoh', (
    tester,
  ) async {
    final auth = await _authWith('consumer');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConsumerProfilePage(authService: auth),
        ),
      ),
    );
    await pumpFrames(tester);

    expect(find.text('Bergabung'), findsNothing);
  });

  testWidgets('kurir tertunda menampilkan tanggal pendaftaran dari backend', (
    tester,
  ) async {
    final auth = await _authWith('courier', dateJoined: joined);
    await tester.pumpWidget(
      MaterialApp(
        home: CourierPendingPage(
          authService: auth,
        ),
      ),
    );
    await pumpFrames(tester);

    expect(find.text('Didaftarkan'), findsOneWidget);
    expect(find.text('5 Okt 2026'), findsOneWidget);
  });
}
