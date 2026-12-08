import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/core/network/session_cookie_store.dart';
import 'package:greenloop_mobile/features/auth/presentation/auth_pages.dart';
import 'package:greenloop_mobile/features/auth/presentation/delete_account_action.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:greenloop_mobile/features/consumer/presentation/consumer_profile_page.dart';
import 'package:greenloop_mobile/features/courier/data/courier_service.dart';
import 'package:greenloop_mobile/features/courier/presentation/courier_secondary_pages.dart';
import 'package:greenloop_mobile/features/profile/presentation/profile_pages.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _profile = {
  'user': {'id': 1, 'username': 'greenloop_user', 'email': 'user@example.com'},
  'role': 'consumer',
};

Future<AuthService> _signedInService({
  required http.Client client,
  SessionCookieStore? cookieStore,
}) async {
  final auth = AuthService(
    apiClient: ApiClient(client: client, cookieStore: cookieStore),
  );
  await auth.login(username: 'greenloop_user', password: 'correct-password');
  return auth;
}

void main() {
  group('AuthService.deleteAccount', () {
    test(
      'sends a CSRF protected JSON DELETE and clears local session on success',
      () async {
        http.Request? deleteRequest;
        final client = MockClient((request) async {
          if (request.url.path == '/api/auth/csrf/') {
            return http.Response('{"csrf_token":"fresh-csrf"}', 200);
          }
          if (request.url.path == '/api/auth/login/') {
            return http.Response(jsonEncode({'profile': _profile}), 200);
          }
          if (request.url.path == '/api/auth/profile/' &&
              request.method == 'DELETE') {
            deleteRequest = request;
            return http.Response(
              '{"detail":"Akun berhasil dinonaktifkan."}',
              200,
            );
          }
          return http.Response('{}', 404);
        });
        final auth = await _signedInService(client: client);
        expect(auth.isAuthenticated, isTrue);

        final result = await auth.deleteAccount(password: 'secret to send');

        expect(deleteRequest, isNotNull);
        expect(
          deleteRequest!.headers['content-type'],
          contains('application/json'),
        );
        expect(deleteRequest!.headers['x-csrftoken'], isNotEmpty);
        expect(jsonDecode(deleteRequest!.body), {'password': 'secret to send'});
        expect(auth.isAuthenticated, isFalse);
        expect(auth.currentUser, isNull);
        expect(auth.apiClient.csrfToken, isNull);
        expect(result.localCookieCleared, isTrue);
      },
    );

    test(
      'backend validation error is surfaced and does not clear session',
      () async {
        final client = MockClient((request) async {
          if (request.url.path == '/api/auth/csrf/') {
            return http.Response('{"csrf_token":"csrf"}', 200);
          }
          if (request.url.path == '/api/auth/login/') {
            return http.Response(jsonEncode({'profile': _profile}), 200);
          }
          if (request.method == 'DELETE') {
            return http.Response(
              '{"password":["Password saat ini salah."]}',
              400,
            );
          }
          return http.Response('{}', 404);
        });
        final auth = await _signedInService(client: client);

        await expectLater(
          auth.deleteAccount(password: 'wrong'),
          throwsA(
            isA<ApiException>().having(
              (error) => error.message,
              'message',
              contains('Password saat ini salah.'),
            ),
          ),
        );
        expect(auth.isAuthenticated, isTrue);
      },
    );

    test('409 backend detail is surfaced without logging out', () async {
      final client = MockClient((request) async {
        if (request.url.path == '/api/auth/csrf/') {
          return http.Response('{"csrf_token":"csrf"}', 200);
        }
        if (request.url.path == '/api/auth/login/') {
          return http.Response(jsonEncode({'profile': _profile}), 200);
        }
        if (request.method == 'DELETE') {
          return http.Response(
            '{"detail":"Akun masih memiliki penjemputan aktif."}',
            409,
          );
        }
        return http.Response('{}', 404);
      });
      final auth = await _signedInService(client: client);

      await expectLater(
        auth.deleteAccount(password: 'correct-password'),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            'Akun masih memiliki penjemputan aktif.',
          ),
        ),
      );
      expect(auth.isAuthenticated, isTrue);
    });
  });

  testWidgets(
    'delete account action appears for Consumer, Mitra, and Courier',
    (tester) async {
      final client = MockClient((request) async {
        if (request.url.path == '/api/courier/profile/') {
          return http.Response(
            jsonEncode({
              'ok': true,
              'data': {'full_name': 'Kurir Uji', 'username': 'kurir'},
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });
      final api = ApiClient(client: client);
      final auth = AuthService(apiClient: api);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ConsumerProfilePage(authService: auth)),
        ),
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('delete-account-button')),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const Key('delete-account-button')), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: ProfilePage(role: UserRole.mitra, authService: auth),
        ),
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('delete-account-button')),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const Key('delete-account-button')), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: CourierProfilePage(
            service: CourierService(api, null),
            authService: auth,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('delete-account-button')),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const Key('delete-account-button')), findsOneWidget);
    },
  );

  testWidgets(
    'confirmation dialog requires password and success returns to Welcome',
    (tester) async {
      var deleteRequests = 0;
      String? requestBody;
      final client = MockClient((request) async {
        if (request.url.path == '/api/auth/csrf/') {
          return http.Response('{"csrf_token":"csrf"}', 200);
        }
        if (request.url.path == '/api/auth/profile/' &&
            request.method == 'DELETE') {
          deleteRequests++;
          requestBody = request.body;
          return http.Response(
            '{"detail":"Akun berhasil dinonaktifkan."}',
            200,
          );
        }
        return http.Response('{}', 404);
      });
      final auth = AuthService(apiClient: ApiClient(client: client));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: DeleteAccountAction(authService: auth)),
        ),
      );
      await tester.tap(find.byKey(const Key('delete-account-button')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('kamu tidak dapat login kembali.'),
        findsOneWidget,
      );
      expect(deleteRequests, 0);

      await tester.enterText(
        find.byKey(const Key('delete-account-password')),
        'current-password',
      );
      await tester.tap(find.byKey(const Key('delete-account-submit')));
      await tester.pumpAndSettle();

      expect(deleteRequests, 1);
      expect(jsonDecode(requestBody!), {'password': 'current-password'});
      expect(find.byType(WelcomePage), findsOneWidget);
    },
  );

  testWidgets(
    'wrong password and Courier conflict stay in dialog with backend error',
    (tester) async {
      var responseStatus = 400;
      final client = MockClient((request) async {
        if (request.url.path == '/api/auth/csrf/') {
          return http.Response('{"csrf_token":"csrf"}', 200);
        }
        if (request.method == 'DELETE') {
          return responseStatus == 400
              ? http.Response('{"password":["Password saat ini salah."]}', 400)
              : http.Response(
                  '{"detail":"Kurir masih memiliki assignment aktif."}',
                  409,
                );
        }
        return http.Response('{}', 404);
      });
      final auth = AuthService(apiClient: ApiClient(client: client));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: DeleteAccountAction(authService: auth)),
        ),
      );
      await tester.tap(find.byKey(const Key('delete-account-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('delete-account-password')),
        'bad-password',
      );
      await tester.tap(find.byKey(const Key('delete-account-submit')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Password saat ini salah.'), findsOneWidget);
      expect(find.byType(WelcomePage), findsNothing);

      responseStatus = 409;
      await tester.enterText(
        find.byKey(const Key('delete-account-password')),
        'correct-password',
      );
      await tester.tap(find.byKey(const Key('delete-account-submit')));
      await tester.pumpAndSettle();
      expect(
        find.text('Kurir masih memiliki assignment aktif.'),
        findsOneWidget,
      );
      expect(find.byType(AlertDialog), findsOneWidget);
    },
  );

  testWidgets(
    'network failure is explicit and loading prevents duplicate requests',
    (tester) async {
      final pendingResponse = Completer<http.Response>();
      var deleteRequests = 0;
      final client = MockClient((request) async {
        if (request.url.path == '/api/auth/csrf/') {
          return http.Response('{"csrf_token":"csrf"}', 200);
        }
        if (request.method == 'DELETE') {
          deleteRequests++;
          return pendingResponse.future;
        }
        return http.Response('{}', 404);
      });
      final auth = AuthService(apiClient: ApiClient(client: client));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: DeleteAccountAction(authService: auth)),
        ),
      );
      await tester.tap(find.byKey(const Key('delete-account-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('delete-account-password')),
        'correct-password',
      );
      await tester.tap(find.byKey(const Key('delete-account-submit')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('delete-account-submit')));
      expect(deleteRequests, 1);

      pendingResponse.completeError(http.ClientException('offline'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Akun belum tentu dinonaktifkan'),
        findsOneWidget,
      );
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.byType(WelcomePage), findsNothing);
    },
  );
}
