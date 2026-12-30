import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/core/network/session_cookie_client.dart';
import 'package:greenloop_mobile/core/network/session_cookie_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('ApiClient', () {
    test(
      'native loopback HTTP flow sends Django CSRF cookie and token',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        String? receivedCookie;
        String? receivedCsrfHeader;
        final serverTask = server.listen((request) async {
          if (request.uri.path == '/api/auth/csrf/') {
            request.response.headers.add(
              'set-cookie',
              'csrftoken=django-csrf-secret; Path=/; SameSite=Lax',
            );
            request.response.headers.contentType = ContentType.json;
            request.response.write('{"csrf_token":"django-masked-token"}');
            await request.response.close();
            return;
          }

          receivedCookie = request.headers.value('cookie');
          receivedCsrfHeader = request.headers.value('X-CSRFToken');
          final accepted =
              receivedCookie?.contains('csrftoken=django-csrf-secret') ==
                  true &&
              receivedCsrfHeader == 'django-masked-token';
          request.response.statusCode = accepted ? 200 : 403;
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            accepted ? '{"ok":true}' : '{"detail":"CSRF"}',
          );
          if (accepted) {
            request.response.headers.add(
              'set-cookie',
              'sessionid=django-session; Path=/; HttpOnly',
            );
          }
          await request.response.close();
        });
        final origin = Uri.parse('http://127.0.0.1:${server.port}');
        final store = MemorySessionCookieStore();
        final api = ApiClient(baseUrl: origin.toString(), cookieStore: store);

        try {
          final response = await api.post(
            '/api/auth/login/',
            body: const {'username': 'test', 'password': 'secret'},
          );

          expect(response.statusCode, 200);
          expect(receivedCookie, contains('csrftoken=django-csrf-secret'));
          expect(receivedCsrfHeader, 'django-masked-token');
          expect(
            await store.read(origin, SessionCookieName.sessionId),
            'django-session',
          );
        } finally {
          api.close();
          await serverTask.cancel();
          await server.close(force: true);
        }
      },
    );

    test(
      'stores and sends Django CSRF cookie with its matching header token',
      () async {
        final origin = Uri.parse('https://api.greenloop.test');
        final store = MemorySessionCookieStore();
        String? loginCookie;
        String? loginCsrfHeader;
        final client = ApiClient(
          baseUrl: origin.toString(),
          cookieStore: store,
          client: MockClient((request) async {
            if (request.url.path == '/api/auth/csrf/') {
              return http.Response(
                '{"csrf_token":"masked-token-from-bootstrap"}',
                200,
                headers: {
                  'set-cookie': 'csrftoken=csrf-secret-from-bootstrap; Path=/; SameSite=Lax',
                },
              );
            }
            loginCookie = request.headers['cookie'];
            loginCsrfHeader = request.headers['X-CSRFToken'];
            return http.Response(
              '{"detail":"Login berhasil."}',
              200,
              headers: {
                'set-cookie': 'sessionid=server-session; Path=/; HttpOnly, csrftoken=rotated-csrf-secret; Path=/; SameSite=Lax',
              },
            );
          }),
        );

        final response = await client.post(
          '/api/auth/login/',
          body: const {'username': 'tester', 'password': 'secret'},
        );

        expect(response.statusCode, 200);
        expect(loginCookie, 'csrftoken=csrf-secret-from-bootstrap');
        expect(loginCsrfHeader, 'masked-token-from-bootstrap');
        expect(
          await store.read(origin, SessionCookieName.sessionId),
          'server-session',
        );
        expect(
          await store.read(origin, SessionCookieName.csrfToken),
          'rotated-csrf-secret',
        );
        expect(client.csrfToken, 'masked-token-from-bootstrap');
      },
    );

    test('fetches and attaches CSRF token on POST', () async {
      var csrfCallCount = 0;
      var postCallCount = 0;
      String? sentCsrfToken;

      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/auth/csrf/') {
          csrfCallCount++;
          return http.Response(
            jsonEncode({'csrf_token': 'test-csrf-token-123'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        if (request.url.path == '/api/auth/login/') {
          postCallCount++;
          sentCsrfToken = request.headers['X-CSRFToken'];
          return http.Response(
            jsonEncode({
              'detail': 'Login berhasil.',
              'csrf_token': 'rotated-token-456',
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        return http.Response('Not Found', 404);
      });

      final client = ApiClient(
        baseUrl: 'http://localhost:8000',
        client: mockClient,
      );

      final response = await client.post(
        '/api/auth/login/',
        body: {'username': 'tester', 'password': 'password'},
      );

      expect(response.statusCode, 200);
      expect(csrfCallCount, 1);
      expect(postCallCount, 1);
      expect(sentCsrfToken, 'test-csrf-token-123');
      // Token rotated and updated from response
      expect(client.csrfToken, 'rotated-token-456');
    });

    test('parses Django error detail and field validation errors', () {
      final responseWithDetail = http.Response(
        jsonEncode({'detail': 'Username atau password salah.'}),
        401,
      );
      final exception1 = ApiException.fromResponse(responseWithDetail);
      expect(exception1.statusCode, 401);
      expect(exception1.message, 'Username atau password salah.');

      final responseWithErrors = http.Response(
        jsonEncode({
          'errors': {
            'username': [
              {'message': 'Username sudah digunakan.', 'code': 'unique'},
            ],
          },
        }),
        400,
      );
      final exception2 = ApiException.fromResponse(responseWithErrors);
      expect(exception2.statusCode, 400);
      expect(
        exception2.message,
        contains('username: Username sudah digunakan.'),
      );
    });

    test('restores the session cookie before requests and shares it with multipart', () async {
      final store = MemorySessionCookieStore();
      final origin = Uri.parse('https://api.greenloop.test');
      await store.write(
        origin,
        SessionCookieName.sessionId,
        'restored-session',
      );
      await store.write(origin, SessionCookieName.csrfToken, 'restored-csrf');
      final sentCookies = <String?>[];
      final mockClient = MockClient((request) async {
        sentCookies.add(request.headers['cookie']);
        if (request.url.path == '/api/auth/profile/') {
          return http.Response(
            '{}',
            200,
            headers: {
              'set-cookie': 'sessionid=rotated-session; Path=/; HttpOnly',
            },
          );
        }
        return http.Response('{}', 201);
      });
      final client = ApiClient(
        baseUrl: origin.toString(),
        client: mockClient,
        cookieStore: store,
      );

      await client.get('/api/auth/profile/');
      await client.postMultipart(
        '/api/upload/',
        fields: const {},
        fileField: 'file',
        fileBytes: const [1, 2, 3],
        filename: 'sample.bin',
        requireCsrf: false,
      );

      expect(sentCookies, [
        'sessionid=restored-session; csrftoken=restored-csrf',
        'sessionid=rotated-session; csrftoken=restored-csrf',
      ]);
      expect(
        await store.read(origin, SessionCookieName.sessionId),
        'rotated-session',
      );
      expect(
        await store.read(origin, SessionCookieName.csrfToken),
        'restored-csrf',
      );
    });

    test('sends the session cookie when the address has a query', () async {
      final origin = Uri.parse('https://api.greenloop.test');
      final store = MemorySessionCookieStore();
      await store.write(origin, SessionCookieName.sessionId, 'saved-session');
      final cookies = <String?>[];
      final client = ApiClient(
        baseUrl: origin.toString(),
        cookieStore: store,
        client: MockClient((request) async {
          cookies.add(request.headers['cookie']);
          return http.Response('{}', 200);
        }),
      );

      await client.get('/api/courier/profile/');
      await client.get('/api/courier/history/?filter=all');

      expect(cookies, ['sessionid=saved-session', 'sessionid=saved-session']);
    });

    test('does not send the saved cookie to a different origin', () async {
      final store = MemorySessionCookieStore();
      final origin = Uri.parse('https://api.greenloop.test');
      await store.write(origin, SessionCookieName.sessionId, 'private-session');
      await store.write(origin, SessionCookieName.csrfToken, 'private-csrf');
      String? sentCookie;
      final mockClient = MockClient((request) async {
        sentCookie = request.headers['cookie'];
        return http.Response('{}', 200);
      });
      final client = SessionCookieClient(
        baseUrl: origin.toString(),
        inner: mockClient,
        store: store,
      );

      await client.initialize();
      final response = await client.send(
        http.Request('GET', Uri.parse('https://other.example.test/api/data/')),
      );

      expect(response.statusCode, 200);
      expect(sentCookie, isNull);
    });

    test(
      'all request methods, including multipart, share both native cookies',
      () async {
        final origin = Uri.parse('https://api.greenloop.test');
        final store = MemorySessionCookieStore();
        await store.write(origin, SessionCookieName.sessionId, 'session-value');
        final sentCookies = <String?>[];
        final sentCsrfHeaders = <String?>[];
        final api = ApiClient(
          baseUrl: origin.toString(),
          cookieStore: store,
          client: MockClient((request) async {
            if (request.url.path == '/api/auth/csrf/') {
              return http.Response(
                '{"csrf_token":"masked-token"}',
                200,
                headers: {'set-cookie': 'csrftoken=csrf-cookie; Path=/'},
              );
            }
            sentCookies.add(request.headers['cookie']);
            sentCsrfHeaders.add(request.headers['X-CSRFToken']);
            return http.Response('{}', 200);
          }),
        );

        await api.fetchCsrfToken();
        await api.get('/get/');
        await api.post('/post/');
        await api.postForm('/form/', fields: const {'value': '1'});
        await api.patch('/patch/', body: const {'value': 1});
        await api.delete('/delete/');
        await api.postMultipart(
          '/multipart/',
          fields: const {'kind': 'profile'},
          fileField: 'file',
          fileBytes: const [1],
          filename: 'one.bin',
        );

        expect(sentCookies, hasLength(6));
        expect(
          sentCookies,
          everyElement('sessionid=session-value; csrftoken=csrf-cookie'),
        );
        expect(sentCsrfHeaders.first, isNull);
        expect(sentCsrfHeaders.skip(1), everyElement('masked-token'));
      },
    );

    test('updates and clears session and CSRF cookies independently', () async {
      final origin = Uri.parse('https://api.greenloop.test');
      final store = MemorySessionCookieStore();
      await store.write(origin, SessionCookieName.sessionId, 'old-session');
      await store.write(origin, SessionCookieName.csrfToken, 'old-csrf');
      final api = ApiClient(
        baseUrl: origin.toString(),
        cookieStore: store,
        client: MockClient(
          (request) async => http.Response(
            '{}',
            200,
            headers: {
              'set-cookie': 'sessionid=new-session; Path=/; HttpOnly, csrftoken=new-csrf; Path=/; SameSite=Lax',
            },
          ),
        ),
      );

      await api.get('/rotate/');
      expect(
        await store.read(origin, SessionCookieName.sessionId),
        'new-session',
      );
      expect(await store.read(origin, SessionCookieName.csrfToken), 'new-csrf');

      await api.clearSessionCookie();
      expect(await store.read(origin, SessionCookieName.sessionId), isNull);
      expect(await store.read(origin, SessionCookieName.csrfToken), isNull);
    });

    test('applies Secure attribute independently to each cookie', () async {
      final origin = Uri.parse('http://api.greenloop.test');
      final store = MemorySessionCookieStore();
      final sentCookies = <String?>[];
      var requestCount = 0;
      final api = ApiClient(
        baseUrl: origin.toString(),
        cookieStore: store,
        client: MockClient((request) async {
          requestCount++;
          if (requestCount == 1) {
            return http.Response(
              '{}',
              200,
              headers: {
                'set-cookie': 'sessionid=secure-session; Path=/; Secure; HttpOnly, csrftoken=plain-csrf; Path=/',
              },
            );
          }
          sentCookies.add(request.headers['cookie']);
          return http.Response('{}', 200);
        }),
      );

      await api.get('/bootstrap/');
      await api.get('/next/');

      expect(sentCookies, ['csrftoken=plain-csrf']);
      expect(await store.read(origin, SessionCookieName.sessionId), isNull);
      expect(
        await store.read(origin, SessionCookieName.csrfToken),
        'plain-csrf',
      );
      api.close();
    });

    test(
      'late response cannot restore cookies after local session clear',
      () async {
        final origin = Uri.parse('https://api.greenloop.test');
        final store = MemorySessionCookieStore();
        await store.write(
          origin,
          SessionCookieName.sessionId,
          'active-session',
        );
        await store.write(origin, SessionCookieName.csrfToken, 'active-csrf');
        final delayedResponse = Completer<http.Response>();
        final requestStarted = Completer<void>();
        final api = ApiClient(
          baseUrl: origin.toString(),
          cookieStore: store,
          client: MockClient((request) {
            requestStarted.complete();
            return delayedResponse.future;
          }),
        );

        final request = api.get('/api/auth/profile/');
        await requestStarted.future;
        await api.clearSessionCookie();
        delayedResponse.complete(
          http.Response(
            '{}',
            200,
            headers: {
              'set-cookie': 'sessionid=late-session; Path=/; HttpOnly, csrftoken=late-csrf; Path=/',
            },
          ),
        );
        await request;

        expect(await store.read(origin, SessionCookieName.sessionId), isNull);
        expect(await store.read(origin, SessionCookieName.csrfToken), isNull);
        api.close();
      },
    );

    for (final statusCode in [301, 302, 303, 307, 308]) {
      test(
        'does not follow HTTP $statusCode or store its session cookie',
        () async {
          final store = MemorySessionCookieStore();
          final origin = Uri.parse('https://api.greenloop.test');
          await store.write(
            origin,
            SessionCookieName.sessionId,
            'existing-session',
          );
          final requests = <http.BaseRequest>[];
          final mockClient = MockClient((request) async {
            requests.add(request);
            return http.Response(
              '{}',
              statusCode,
              headers: {
                'location':
                    'https://canonical.greenloop.test/api/auth/profile/',
                'set-cookie':
                    'sessionid=redirect-session; Path=/; HttpOnly; Secure',
              },
            );
          });
          final api = ApiClient(
            baseUrl: origin.toString(),
            client: mockClient,
            cookieStore: store,
          );

          await expectLater(
            api.get('/api/auth/profile/'),
            throwsA(
              isA<ApiException>()
                  .having((error) => error.statusCode, 'statusCode', statusCode)
                  .having(
                    (error) => error.message,
                    'message',
                    allOf(contains('redirect HTTP'), contains('API_BASE_URL')),
                  ),
            ),
          );

          expect(requests, hasLength(1));
          expect(requests.single.url.origin, origin.origin);
          expect(requests.single.followRedirects, isFalse);
          expect(
            requests.single.headers['cookie'],
            'sessionid=existing-session',
          );
          expect(
            await store.read(origin, SessionCookieName.sessionId),
            'existing-session',
          );
          expect(api.baseUrl, origin.toString());
        },
      );
    }

    for (final operation in [
      'GET',
      'POST',
      'POST form',
      'PATCH',
      'DELETE',
      'CSRF bootstrap',
      'login POST',
      'profile GET',
      'multipart POST',
    ]) {
      test('$operation exposes a clear error for an API redirect', () async {
        final origin = Uri.parse('https://api.greenloop.test');
        final requests = <http.BaseRequest>[];
        final mockClient = MockClient((request) async {
          requests.add(request);
          if (request.url.path == '/api/auth/csrf/' &&
              operation != 'CSRF bootstrap') {
            return http.Response('{"csrf_token":"csrf"}', 200);
          }
          return http.Response(
            '{}',
            302,
            headers: {
              'location': '/canonical/api/',
              'set-cookie': 'sessionid=ambiguous-session; Path=/; HttpOnly',
            },
          );
        });
        final api = ApiClient(baseUrl: origin.toString(), client: mockClient);

        Future<Object?> sendRequest() => switch (operation) {
          'GET' || 'profile GET' => api.get('/api/auth/profile/'),
          'POST' || 'login POST' => api.post(
            '/api/auth/login/',
            body: const {'username': 'test'},
          ),
          'POST form' => api.postForm(
            '/api/legacy/',
            fields: const {'field': 'value'},
          ),
          'PATCH' => api.patch('/api/auth/profile/', body: const {'name': 'x'}),
          'DELETE' => api.delete('/api/auth/profile/'),
          'CSRF bootstrap' => api.fetchCsrfToken(),
          'multipart POST' => api.postMultipart(
            '/api/upload/',
            fields: const {'kind': 'profile'},
            fileField: 'file',
            fileBytes: const [1, 2, 3],
            filename: 'test.bin',
            requireCsrf: false,
          ),
          _ => throw StateError('Unknown operation $operation'),
        };

        await expectLater(
          sendRequest(),
          throwsA(
            isA<ApiException>()
                .having((error) => error.statusCode, 'statusCode', 302)
                .having(
                  (error) => error.message,
                  'message',
                  contains('API_BASE_URL'),
                ),
          ),
        );

        expect(requests.last.url.origin, origin.origin);
        expect(requests.last.followRedirects, isFalse);
        if (operation == 'multipart POST') {
          expect(requests, hasLength(1));
          expect(
            requests.single.headers['content-type'],
            startsWith('multipart/form-data; boundary='),
          );
        }
      });
    }
  });
}
