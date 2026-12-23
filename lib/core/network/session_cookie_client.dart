import 'package:http/http.dart' as http;

import 'session_cookie_store.dart';

/// The native client's sole owner of session-cookie persistence and headers.
class SessionCookieClient extends http.BaseClient {
  SessionCookieClient({
    required String baseUrl,
    required this.inner,
    required this.store,
  }) : _apiOrigin = _originOf(Uri.parse(baseUrl));

  final http.Client inner;
  final SessionCookieStore store;
  final Uri _apiOrigin;
  Future<void>? _initialization;
  Future<void> _persistenceQueue = Future<void>.value();
  int _cookieGeneration = 0;
  final Map<SessionCookieName, String> _cookies = {};
  final Map<SessionCookieName, String> _pendingWrites = {};
  final Set<SessionCookieName> _pendingDeletes = {};

  // Uri.replace(query: null) keeps the query, so build the origin from scratch.
  static Uri _originOf(Uri uri) =>
      Uri(scheme: uri.scheme, host: uri.host, port: uri.port);

  bool _isApiOrigin(Uri uri) => _originOf(uri) == _apiOrigin;

  /// Completes once the saved cookie has been restored.
  Future<void> initialize() {
    final existing = _initialization;
    if (existing != null) return existing;

    late final Future<void> initialization;
    initialization = _restore().catchError((Object error, StackTrace stack) {
      _initialization = null;
      Error.throwWithStackTrace(error, stack);
    });
    _initialization = initialization;
    return initialization;
  }

  Future<void> _restore() async {
    for (final cookie in SessionCookieName.values) {
      final value = await store.read(_apiOrigin, cookie);
      if (value != null && value.isNotEmpty) _cookies[cookie] = value;
    }
  }

  Future<void> clearSessionCookie() async {
    await initialize();
    // Responses from requests already in flight must not recreate a cookie
    // after logout/session invalidation has begun.
    _cookieGeneration++;
    _cookies.clear();
    _pendingWrites.clear();
    _pendingDeletes.addAll(SessionCookieName.values);
    await persistPendingCookies();
  }

  /// Retries cookie writes/deletes that failed after an HTTP response arrived.
  /// The response itself is never hidden by a local storage failure.
  Future<void> persistPendingCookies() async {
    await initialize();
    final operation = _persistenceQueue.then((_) => _persistPendingCookies());
    _persistenceQueue = operation.catchError((Object _) {});
    return operation;
  }

  Future<void> _persistPendingCookies() async {
    Object? firstError;
    for (final cookie in SessionCookieName.values) {
      try {
        if (_pendingDeletes.contains(cookie)) {
          await store.delete(_apiOrigin, cookie);
          _pendingDeletes.remove(cookie);
        } else if (_pendingWrites.containsKey(cookie)) {
          final value = _pendingWrites[cookie]!;
          await store.write(_apiOrigin, cookie, value);
          if (_pendingWrites[cookie] == value) _pendingWrites.remove(cookie);
        }
      } catch (error) {
        firstError ??= error;
      }
    }
    if (firstError != null) throw firstError;
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    await initialize();
    final requestGeneration = _cookieGeneration;

    // Do not let caller-provided or persisted cookies escape the API origin.
    request.headers.removeWhere((name, _) => name.toLowerCase() == 'cookie');
    if (_isApiOrigin(request.url) && _cookies.isNotEmpty) {
      request.headers['Cookie'] = _cookies.entries
          .map((entry) => '${entry.key.cookieName}=${entry.value}')
          .join('; ');
    }

    // Avoid implicit redirects carrying a Cookie header to another origin.
    request.followRedirects = false;
    final response = await inner.send(request);
    final isRedirect = response.statusCode >= 300 && response.statusCode < 400;
    if (_isApiOrigin(request.url) &&
        !isRedirect &&
        requestGeneration == _cookieGeneration) {
      // Do not allow a secure-storage error to mask the server's HTTP result.
      // Authentication bootstrap retries persistence before marking the user
      // authenticated, while ordinary requests still receive their response.
      await _captureCookies(response.headers['set-cookie']);
    }
    return response;
  }

  Future<void> _captureCookies(String? setCookieHeader) async {
    if (setCookieHeader == null) return;

    // package:http may join repeated Set-Cookie headers with commas. Django's
    // cookie values do not contain commas or semicolons; the boundary matcher
    // also tolerates the comma inside an Expires attribute.
    final matches = RegExp(
      r'(?:^|,\s*)(sessionid|csrftoken)=([^;,]*)',
      caseSensitive: false,
    ).allMatches(setCookieHeader).toList(growable: false);
    for (var index = 0; index < matches.length; index++) {
      final match = matches[index];
      final cookie = SessionCookieName.values.firstWhere(
        (candidate) =>
            candidate.cookieName.toLowerCase() == match.group(1)!.toLowerCase(),
      );
      final attributesEnd = index + 1 < matches.length
          ? matches[index + 1].start
          : setCookieHeader.length;
      final attributes = setCookieHeader.substring(match.end, attributesEnd);
      final secureOnly = RegExp(
        r';\s*secure(?:\s*;|\s*,|$)',
        caseSensitive: false,
      ).hasMatch(attributes);
      final value = match.group(2)!.trim();

      // Apply each cookie's Secure attribute independently. On an HTTPS API
      // origin both cookies are transported securely; on HTTP, a cookie that
      // the server marked Secure must never be persisted or sent.
      if (secureOnly && _apiOrigin.scheme != 'https') {
        _cookies.remove(cookie);
        _pendingWrites.remove(cookie);
        _pendingDeletes.add(cookie);
        continue;
      }

      if (value.isEmpty) {
        _cookies.remove(cookie);
        _pendingWrites.remove(cookie);
        _pendingDeletes.add(cookie);
      } else {
        _cookies[cookie] = value;
        _pendingDeletes.remove(cookie);
        _pendingWrites[cookie] = value;
      }
    }

    try {
      await persistPendingCookies();
    } catch (_) {
      // Keep the in-memory cookie and pending operation. The HTTP response is
      // still returned so callers can classify server success/failure. Auth
      // bootstrap explicitly retries persistence before completing login.
    }
  }

  @override
  void close() => inner.close();
}
