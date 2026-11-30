import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/core/network/session_cookie_store.dart';
import 'package:greenloop_mobile/features/auth/data/auth_models.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FailingDeleteSessionCookieStore implements SessionCookieStore {
  final Map<SessionCookieName, String> values = {
    SessionCookieName.sessionId: 'saved-session',
  };

  String? get value => values[SessionCookieName.sessionId];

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

class _FailingWriteSessionCookieStore implements SessionCookieStore {
  @override
  Future<String?> read(Uri apiOrigin, SessionCookieName cookie) async => null;

  @override
  Future<void> write(
    Uri apiOrigin,
    SessionCookieName cookie,
    String value,
  ) async {
    throw StateError('secure storage write failed');
  }

  @override
  Future<void> delete(Uri apiOrigin, SessionCookieName cookie) async {}
}

class _BootstrapRetryHarness {
  _BootstrapRetryHarness({required this.service});

  final AuthService service;
  final Completer<http.Response> delayedBootstrap = Completer<http.Response>();
  final Completer<void> delayedBootstrapStarted = Completer<void>();
  int csrfRequests = 0;
  int authRequests = 0;
}

Future<_BootstrapRetryHarness> _createBootstrapRetryHarness() async {
  late final _BootstrapRetryHarness harness;
  final client = MockClient((request) async {
    if (request.url.path == '/api/auth/csrf/') {
      harness.csrfRequests++;
      if (harness.csrfRequests == 2) {
        return http.Response('{"detail":"bootstrap not ready"}', 503);
      }
      if (harness.csrfRequests == 3) {
        harness.delayedBootstrapStarted.complete();
        return harness.delayedBootstrap.future;
      }
      return http.Response('{"csrf_token":"ready"}', 200);
    }
    if (request.url.path == '/api/auth/login/') {
      harness.authRequests++;
      return http.Response(
        jsonEncode({
          'profile': {
            'user': {
              'id': 92,
              'username': 'pending_user',
              'email': 'pending@example.com',
            },
            'role': 'consumer',
          },
        }),
        200,
      );
    }
    if (request.url.path == '/api/auth/profile/') {
      return http.Response(
        jsonEncode({
          'user': {
            'id': 92,
            'username': 'pending_user',
            'email': 'pending@example.com',
          },
          'role': 'consumer',
        }),
        200,
      );
    }
    return http.Response('{}', 404);
  });
  harness = _BootstrapRetryHarness(
    service: AuthService(apiClient: ApiClient(client: client)),
  );
  await expectLater(
    harness.service.login(username: 'pending_user', password: 'secret'),
    throwsA(isA<SessionBootstrapException>()),
  );
  return harness;
}

void main() {
  group('AuthService', () {
    late AuthService authService;
    late Map<String, dynamic> mockResponses;
    late Map<String, int> statusCodes;
    final capturedRequests = <http.BaseRequest>[];

    setUp(() {
      capturedRequests.clear();
      statusCodes = {};
      mockResponses = {
        '/api/auth/csrf/': {'csrf_token': 'test-csrf-123'},
      };

      final mockClient = MockClient((request) async {
        capturedRequests.add(request);
        final path = request.url.path;
        final status = statusCodes[path] ?? 200;
        final body = mockResponses[path] ?? {};

        return http.Response(
          jsonEncode(body),
          status,
          headers: {'content-type': 'application/json'},
        );
      });

      final apiClient = ApiClient(
        baseUrl: 'http://localhost:8000',
        client: mockClient,
      );

      authService = AuthService(apiClient: apiClient);
    });

    test('login success sets currentUser and notifies listeners', () async {
      mockResponses['/api/auth/login/'] = {
        'detail': 'Login berhasil.',
        'profile': {
          'user': {
            'id': 1,
            'username': 'andi',
            'email': 'andi@example.com',
            'first_name': '',
            'last_name': '',
          },
          'role': 'consumer',
          'mitra_profile': null,
          'courier_profile': null,
        },
        'csrf_token': 'new-session-csrf-456',
      };

      var notified = false;
      authService.currentUserNotifier.addListener(() {
        notified = true;
      });

      final profile = await authService.login(
        username: 'andi',
        password: 'password123',
      );

      expect(profile.user.username, 'andi');
      expect(profile.role, UserRole.consumer);
      expect(authService.isAuthenticated, isTrue);
      expect(authService.currentUser?.user.id, 1);
      expect(notified, isTrue);
      // Login re-bootstraps CSRF after Django rotates the session.
      expect(authService.apiClient.csrfToken, 'test-csrf-123');
    });

    test('secure storage failure after accepted login is not classified as auth failure', () async {
      final origin = Uri.parse('https://api.greenloop.test');
      var loginRequests = 0;
      final client = MockClient((request) async {
        if (request.url.path == '/api/auth/csrf/') {
          return http.Response(
            '{"csrf_token":"masked-csrf"}',
            200,
            headers: {'set-cookie': 'csrftoken=csrf-secret; Path=/'},
          );
        }
        if (request.url.path == '/api/auth/login/') {
          loginRequests++;
          return http.Response(
            jsonEncode({
              'profile': {
                'user': {
                  'id': 8,
                  'username': 'storage_user',
                  'email': 'storage@example.com',
                },
                'role': 'consumer',
              },
            }),
            200,
            headers: {
              'set-cookie': 'sessionid=server-accepted; Path=/; HttpOnly, csrftoken=next-csrf; Path=/',
            },
          );
        }
        return http.Response('{}', 404);
      });
      final service = AuthService(
        apiClient: ApiClient(
          baseUrl: origin.toString(),
          client: client,
          cookieStore: _FailingWriteSessionCookieStore(),
        ),
      );

      await expectLater(
        service.login(username: 'storage_user', password: 'secret'),
        throwsA(isA<SessionBootstrapException>()),
      );

      expect(loginRequests, 1);
      expect(service.currentUser, isNull);
      expect(service.isAuthenticated, isFalse);
      await expectLater(
        service.retrySessionBootstrap(),
        throwsA(isA<SessionBootstrapException>()),
      );
      expect(loginRequests, 1);
    });

    test(
      'login failure throws ApiException with backend error message',
      () async {
        statusCodes['/api/auth/login/'] = 401;
        mockResponses['/api/auth/login/'] = {
          'detail': 'Username atau password salah.',
        };

        expect(
          () => authService.login(username: 'andi', password: 'wrongpassword'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 401)
                .having(
                  (e) => e.message,
                  'message',
                  'Username atau password salah.',
                ),
          ),
        );

        expect(authService.isAuthenticated, isFalse);
        expect(authService.currentUser, isNull);
      },
    );

    test('register success stores profile and establishes session', () async {
      statusCodes['/api/auth/register/'] = 201;
      mockResponses['/api/auth/register/'] = {
        'detail': 'Registrasi berhasil.',
        'profile': {
          'user': {
            'id': 2,
            'username': 'mitra_cafe',
            'email': 'cafe@example.com',
            'first_name': '',
            'last_name': '',
          },
          'role': 'mitra',
          'mitra_profile': {
            'business_name': 'Cafe Senja',
            'business_type': 'Kafe',
            'pic_name': 'Afiqah',
            'phone_number': '081234567890',
            'operational_hours': '08:00 - 22:00',
            'courier_notes': null,
          },
          'courier_profile': null,
        },
        'csrf_token': 'register-csrf-789',
      };

      final profile = await authService.register(
        data: {
          'username': 'mitra_cafe',
          'email': 'cafe@example.com',
          'password1': 'StrongPass123!',
          'password2': 'StrongPass123!',
          'role': 'mitra',
          'business_name': 'Cafe Senja',
        },
      );

      expect(profile.user.username, 'mitra_cafe');
      expect(profile.role, UserRole.mitra);
      expect(profile.mitraProfile?.businessName, 'Cafe Senja');
      expect(authService.isAuthenticated, isTrue);
    });

    for (final operation in ['login', 'register']) {
      for (final bootstrapFailure in ['network', 'server']) {
        test(
          '$operation reports successful auth when CSRF bootstrap has $bootstrapFailure failure and can retry',
          () async {
            var authRequestCount = 0;
            var bootstrapCount = 0;
            final client = MockClient((request) async {
              if (request.url.path == '/api/auth/csrf/') {
                bootstrapCount++;
                if (bootstrapCount == 1) {
                  return http.Response('{"csrf_token":"initial"}', 200);
                }
                if (bootstrapCount == 2) {
                  if (bootstrapFailure == 'network') {
                    throw http.ClientException('bootstrap connection failed');
                  }
                  return http.Response('{"detail":"Unavailable"}', 503);
                }
                return http.Response('{"csrf_token":"retried"}', 200);
              }
              if (request.url.path == '/api/auth/login/' ||
                  request.url.path == '/api/auth/register/') {
                authRequestCount++;
                return http.Response(
                  jsonEncode({
                    'profile': {
                      'user': {
                        'id': 77,
                        'username': 'confirmed_user',
                        'email': 'confirmed@example.com',
                      },
                      'role': 'consumer',
                    },
                  }),
                  200,
                  headers: {'content-type': 'application/json'},
                );
              }
              return http.Response('{}', 404);
            });
            final service = AuthService(apiClient: ApiClient(client: client));

            Future<void> authenticate() => operation == 'login'
                ? service.login(username: 'confirmed_user', password: 'secret')
                : service.register(data: {'username': 'confirmed_user'});

            await expectLater(
              authenticate(),
              throwsA(isA<SessionBootstrapException>()),
            );
            expect(service.currentUser, isNull);
            expect(service.isAuthenticated, isFalse);
            expect(authRequestCount, 1);

            final profile = await service.retrySessionBootstrap();
            expect(profile.user.username, 'confirmed_user');
            expect(service.currentUser?.user.username, 'confirmed_user');
            expect(service.isAuthenticated, isTrue);
            expect(
              authRequestCount,
              1,
              reason: 'retry must not repeat authentication',
            );
          },
        );
      }
    }

    test('concurrent bootstrap retries share one successful request', () async {
      final harness = await _createBootstrapRetryHarness();

      final first = harness.service.retrySessionBootstrap();
      final second = harness.service.retrySessionBootstrap();
      expect(identical(first, second), isTrue);
      await harness.delayedBootstrapStarted.future;
      expect(harness.csrfRequests, 3);
      expect(harness.authRequests, 1);
      expect(harness.service.currentUser, isNull);

      harness.delayedBootstrap.complete(
        http.Response('{"csrf_token":"retry-token"}', 200),
      );
      final profiles = await Future.wait([first, second]);

      expect(profiles.map((profile) => profile.user.username), [
        'pending_user',
        'pending_user',
      ]);
      expect(harness.service.currentUser?.user.username, 'pending_user');
      expect(harness.service.isAuthenticated, isTrue);
      expect(harness.csrfRequests, 3);
    });

    test(
      'concurrent bootstrap retries share failure and a later retry works',
      () async {
        final harness = await _createBootstrapRetryHarness();

        final first = harness.service.retrySessionBootstrap();
        final second = harness.service.retrySessionBootstrap();
        expect(identical(first, second), isTrue);
        await harness.delayedBootstrapStarted.future;
        expect(harness.csrfRequests, 3);
        final bothRetries = Future.wait([first, second]);
        harness.delayedBootstrap.completeError(
          http.ClientException('bootstrap temporarily unavailable'),
        );

        await expectLater(
          bothRetries,
          throwsA(isA<SessionBootstrapException>()),
        );
        expect(harness.service.currentUser, isNull);
        expect(harness.service.isAuthenticated, isFalse);
        expect(harness.authRequests, 1);

        final laterProfile = await harness.service.retrySessionBootstrap();
        expect(laterProfile.user.username, 'pending_user');
        expect(harness.service.currentUser?.user.username, 'pending_user');
        expect(harness.service.isAuthenticated, isTrue);
        expect(harness.csrfRequests, 4);
        expect(harness.authRequests, 1);
      },
    );

    test(
      'browser-managed cookie is not classified as native storage failure',
      () {
        final serverSuccess = LogoutResult(
          serverSucceeded: true,
          cookieCleanupStatus: SessionCookieCleanupStatus.browserManaged,
        );
        expect(serverSuccess.status, LogoutStatus.success);
        expect(serverSuccess.browserManagedCookie, isTrue);
        expect(serverSuccess.localCookieCleared, isFalse);

        final serverFailure = LogoutResult(
          serverSucceeded: false,
          cookieCleanupStatus: SessionCookieCleanupStatus.browserManaged,
        );
        expect(serverFailure.status, LogoutStatus.serverFailure);
        expect(serverFailure.browserManagedCookie, isTrue);
      },
    );

    test(
      'register validation error throws ApiException with field details',
      () async {
        statusCodes['/api/auth/register/'] = 400;
        mockResponses['/api/auth/register/'] = {
          'errors': {
            'username': [
              {'message': 'Username sudah digunakan.', 'code': 'unique'},
            ],
          },
        };

        expect(
          () => authService.register(data: {'username': 'andi'}),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 400)
                .having(
                  (e) => e.message,
                  'message',
                  contains('username: Username sudah digunakan.'),
                ),
          ),
        );
      },
    );

    test('logout clears user state and CSRF token', () async {
      // First populate user
      mockResponses['/api/auth/login/'] = {
        'detail': 'Login berhasil.',
        'profile': {
          'user': {'id': 1, 'username': 'andi', 'email': 'andi@example.com'},
          'role': 'consumer',
        },
        'csrf_token': 'temp-token',
      };
      await authService.login(username: 'andi', password: 'password');
      expect(authService.isAuthenticated, isTrue);

      // Now logout
      mockResponses['/api/auth/logout/'] = {'detail': 'Logout berhasil.'};
      final result = await authService.logout();

      expect(authService.isAuthenticated, isFalse);
      expect(authService.currentUser, isNull);
      expect(authService.apiClient.csrfToken, isNull);
      expect(result.status, LogoutStatus.success);
      expect(result.serverSucceeded, isTrue);
      expect(result.localCookieCleared, isTrue);
    });

    test(
      'server logout failure is distinct from successful local cleanup',
      () async {
        final store = MemorySessionCookieStore();
        final origin = Uri.parse('http://localhost:8000');
        final client = MockClient((request) async {
          if (request.url.path == '/api/auth/csrf/') {
            return http.Response('{"csrf_token":"csrf"}', 200);
          }
          if (request.url.path == '/api/auth/login/') {
            return http.Response(
              jsonEncode({
                'profile': {
                  'user': {
                    'id': 1,
                    'username': 'andi',
                    'email': 'a@example.com',
                  },
                  'role': 'consumer',
                },
              }),
              200,
              headers: {
                'set-cookie': 'sessionid=saved-session; Path=/; HttpOnly',
              },
            );
          }
          if (request.url.path == '/api/auth/logout/') {
            return http.Response('{"detail":"Server error"}', 500);
          }
          return http.Response('{}', 404);
        });
        final service = AuthService(
          apiClient: ApiClient(
            baseUrl: origin.toString(),
            client: client,
            cookieStore: store,
          ),
        );
        await service.login(username: 'andi', password: 'password');
        expect(
          await store.read(origin, SessionCookieName.sessionId),
          'saved-session',
        );

        final result = await service.logout();

        expect(result.status, LogoutStatus.serverFailure);
        expect(result.serverSucceeded, isFalse);
        expect(result.serverError, isA<ApiException>());
        expect(result.localCookieCleared, isTrue);
        expect(await store.read(origin, SessionCookieName.sessionId), isNull);
        expect(service.isAuthenticated, isFalse);
        expect(service.currentUser, isNull);
      },
    );

    test(
      'storage deletion failure is exposed while memory state is cleared',
      () async {
        final origin = Uri.parse('http://localhost:8000');
        final store = _FailingDeleteSessionCookieStore();
        final client = MockClient((request) async {
          if (request.url.path == '/api/auth/csrf/') {
            return http.Response('{"csrf_token":"csrf"}', 200);
          }
          if (request.url.path == '/api/auth/login/') {
            return http.Response(
              jsonEncode({
                'profile': {
                  'user': {
                    'id': 1,
                    'username': 'andi',
                    'email': 'a@example.com',
                  },
                  'role': 'consumer',
                },
              }),
              200,
            );
          }
          if (request.url.path == '/api/auth/logout/') {
            return http.Response(
              '{"detail":"Logout berhasil"}',
              200,
              headers: {
                'set-cookie':
                    'sessionid=; Path=/; HttpOnly, csrftoken=; Path=/',
              },
            );
          }
          return http.Response('{}', 404);
        });
        final service = AuthService(
          apiClient: ApiClient(
            baseUrl: origin.toString(),
            client: client,
            cookieStore: store,
          ),
        );
        await service.login(username: 'andi', password: 'password');

        final result = await service.logout();

        expect(result.status, LogoutStatus.storageFailure);
        expect(result.serverSucceeded, isTrue);
        expect(result.localCookieCleared, isFalse);
        expect(result.storageError, isA<StateError>());
        expect(store.value, 'saved-session');
        expect(service.isAuthenticated, isFalse);
        expect(service.currentUser, isNull);
      },
    );

    test('logout network failure still completes local logout', () async {
      final store = MemorySessionCookieStore();
      final origin = Uri.parse('http://localhost:8000');
      await store.write(origin, SessionCookieName.sessionId, 'saved-session');
      var logoutStarted = false;
      final client = MockClient((request) async {
        if (request.url.path == '/api/auth/csrf/') {
          return http.Response('{"csrf_token":"csrf"}', 200);
        }
        if (request.url.path == '/api/auth/login/') {
          return http.Response(
            jsonEncode({
              'profile': {
                'user': {'id': 1, 'username': 'andi', 'email': 'a@example.com'},
                'role': 'consumer',
              },
              'csrf_token': 'csrf',
            }),
            200,
          );
        }
        if (request.url.path == '/api/auth/logout/') {
          logoutStarted = true;
          throw http.ClientException('connection lost');
        }
        return http.Response('{}', 404);
      });
      final service = AuthService(
        apiClient: ApiClient(
          baseUrl: origin.toString(),
          client: client,
          cookieStore: store,
        ),
      );
      await service.login(username: 'andi', password: 'secret');

      final result = await service.logout();

      expect(logoutStarted, isTrue);
      expect(service.isAuthenticated, isFalse);
      expect(result.status, LogoutStatus.serverFailure);
      expect(result.serverError, isA<http.ClientException>());
      expect(result.localCookieCleared, isTrue);
      expect(await store.read(origin, SessionCookieName.sessionId), isNull);
    });

    test('fetchProfile updates currentUser', () async {
      mockResponses['/api/auth/profile/'] = {
        'user': {
          'id': 5,
          'username': 'kurir_budi',
          'email': 'budi@example.com',
        },
        'role': 'courier',
        'courier_profile': {
          'plate_number': 'B 1234 KZT',
          'vehicle_type': 'Motor Box',
        },
      };

      final profile = await authService.fetchProfile();
      expect(profile.user.username, 'kurir_budi');
      expect(profile.role, UserRole.courier);
      expect(profile.courierProfile?.plateNumber, 'B 1234 KZT');
      expect(authService.currentUser?.user.id, 5);
    });

    test(
      'fetchProfile 403 throws without treating generic forbidden as expiry',
      () async {
        statusCodes['/api/auth/profile/'] = 403;
        mockResponses['/api/auth/profile/'] = {'detail': 'Permission denied.'};

        expect(
          () => authService.fetchProfile(),
          throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'statusCode', 403),
          ),
        );
      },
    );

    test('updateProfile updates currentUser with patched profile', () async {
      mockResponses['/api/auth/profile/'] = {
        'user': {
          'id': 1,
          'username': 'renamed_user',
          'email': 'new_email@example.com',
          'first_name': 'New',
          'last_name': 'Name',
        },
        'role': 'consumer',
      };

      final updated = await authService.updateProfile({
        'username': 'renamed_user',
        'email': 'new_email@example.com',
      });

      expect(updated.user.username, 'renamed_user');
      expect(updated.user.displayName, 'New Name');
      expect(authService.currentUser?.user.username, 'renamed_user');
    });

    test('checkSession returns profile on valid session', () async {
      mockResponses['/api/auth/profile/'] = {
        'user': {'id': 8, 'username': 'restored', 'email': 'r@example.com'},
        'role': 'mitra',
      };

      final result = await authService.checkSession();
      expect(result.status, SessionCheckStatus.authenticated);
      expect(result.profile?.user.username, 'restored');
      expect(result.profile?.role, UserRole.mitra);
      expect(authService.isAuthenticated, isTrue);
    });

    test('checkSession clears local session for unauthenticated 403', () async {
      statusCodes['/api/auth/profile/'] = 403;
      mockResponses['/api/auth/profile/'] = {
        'detail': 'Authentication credentials were not provided.',
      };

      final result = await authService.checkSession();
      expect(result.status, SessionCheckStatus.unauthenticated);
      expect(authService.isAuthenticated, isFalse);
    });

    test('expired session deletes persisted cookie', () async {
      final store = MemorySessionCookieStore();
      final origin = Uri.parse('http://localhost:8000');
      await store.write(origin, SessionCookieName.sessionId, 'expired-value');
      final mockClient = MockClient(
        (request) async =>
            http.Response(jsonEncode({'detail': 'Not authenticated.'}), 401),
      );
      final service = AuthService(
        apiClient: ApiClient(
          baseUrl: origin.toString(),
          client: mockClient,
          cookieStore: store,
        ),
      );

      final result = await service.checkSession();

      expect(result.status, SessionCheckStatus.unauthenticated);
      expect(await store.read(origin, SessionCookieName.sessionId), isNull);
    });

    test(
      'checkSession reports cookie cleanup failure separately from expiry',
      () async {
        final origin = Uri.parse('http://localhost:8000');
        final store = _FailingDeleteSessionCookieStore();
        final client = MockClient((request) async {
          if (request.url.path == '/api/auth/csrf/') {
            return http.Response('{"csrf_token":"csrf"}', 200);
          }
          if (request.url.path == '/api/auth/login/') {
            return http.Response(
              jsonEncode({
                'profile': {
                  'user': {
                    'id': 21,
                    'username': 'previously_authenticated',
                    'email': 'old@example.com',
                  },
                  'role': 'consumer',
                },
              }),
              200,
            );
          }
          if (request.url.path == '/api/auth/profile/') {
            return http.Response('{"detail":"Not authenticated."}', 401);
          }
          return http.Response('{}', 404);
        });
        final service = AuthService(
          apiClient: ApiClient(
            baseUrl: origin.toString(),
            client: client,
            cookieStore: store,
          ),
        );

        await service.login(
          username: 'previously_authenticated',
          password: 'secret',
        );
        expect(service.isAuthenticated, isTrue);

        final result = await service.checkSession(force: true);

        expect(result.status, SessionCheckStatus.storageCleanupFailed);
        expect(result.error, isA<StateError>());
        expect(service.currentUser, isNull);
        expect(service.isAuthenticated, isFalse);
        expect(store.value, 'saved-session');
      },
    );

    test('checkSession preserves state for network error', () async {
      final mockThrowingClient = MockClient((request) async {
        throw http.ClientException('Network connection failed');
      });
      final throwingAuthService = AuthService(
        apiClient: ApiClient(client: mockThrowingClient),
      );

      final result = await throwingAuthService.checkSession();
      expect(result.status, SessionCheckStatus.unavailable);
      expect(result.error, isA<http.ClientException>());
      expect(throwingAuthService.isAuthenticated, isFalse);
    });

    test('checkSession preserves authenticated user on server error', () async {
      mockResponses['/api/auth/login/'] = {
        'profile': {
          'user': {'id': 1, 'username': 'andi', 'email': 'andi@example.com'},
          'role': 'consumer',
        },
        'csrf_token': 'temp-token',
      };
      await authService.login(username: 'andi', password: 'password');
      statusCodes['/api/auth/profile/'] = 503;

      final result = await authService.checkSession(force: true);

      expect(result.status, SessionCheckStatus.unavailable);
      expect(result.error, isA<ApiException>());
      expect(authService.currentUser?.user.username, 'andi');
      expect(authService.isAuthenticated, isTrue);
    });

    test(
      'checkSession treats API redirect as unavailable, not session expiry',
      () async {
        final client = MockClient((request) async {
          if (request.url.path == '/api/auth/profile/') {
            return http.Response(
              '{}',
              302,
              headers: {'location': '/canonical/api/auth/profile/'},
            );
          }
          return http.Response('{}', 404);
        });
        final service = AuthService(apiClient: ApiClient(client: client));

        final result = await service.checkSession();

        expect(result.status, SessionCheckStatus.unavailable);
        expect(result.status, isNot(SessionCheckStatus.unauthenticated));
        expect(result.error, isA<ApiException>());
        expect(
          (result.error! as ApiException).message,
          contains('API_BASE_URL'),
        );
        expect(service.currentUser, isNull);
        expect(service.isAuthenticated, isFalse);
      },
    );

    test('checkSession deduplicates concurrent calls', () async {
      var callCount = 0;
      final countingClient = MockClient((request) async {
        if (request.url.path == '/api/auth/profile/') {
          callCount++;
          return http.Response(
            jsonEncode({
              'user': {
                'id': 9,
                'username': 'single_call',
                'email': 's@example.com',
              },
              'role': 'consumer',
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not found', 404);
      });

      final service = AuthService(apiClient: ApiClient(client: countingClient));

      final futures = await Future.wait([
        service.checkSession(),
        service.checkSession(),
        service.checkSession(),
      ]);

      expect(callCount, 1);
      expect(futures[0].profile?.user.username, 'single_call');
      expect(futures[1].profile?.user.username, 'single_call');
      expect(futures[2].profile?.user.username, 'single_call');
    });
  });
}
