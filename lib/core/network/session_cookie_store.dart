/// Persistence boundary for the Django session cookie.
///
/// Implementations store only Django cookie values, never credentials.
enum SessionCookieName {
  sessionId('sessionid'),
  csrfToken('csrftoken');

  const SessionCookieName(this.cookieName);

  final String cookieName;
}

abstract interface class SessionCookieStore {
  Future<String?> read(Uri apiOrigin, SessionCookieName cookie);

  Future<void> write(Uri apiOrigin, SessionCookieName cookie, String value);

  Future<void> delete(Uri apiOrigin, SessionCookieName cookie);
}

/// In-memory implementation for tests and platforms without native storage.
class MemorySessionCookieStore implements SessionCookieStore {
  final Map<String, String> _values = {};

  String _key(Uri origin, SessionCookieName cookie) =>
      '${origin.toString()}|${cookie.cookieName}';

  @override
  Future<String?> read(Uri apiOrigin, SessionCookieName cookie) async =>
      _values[_key(apiOrigin, cookie)];

  @override
  Future<void> write(
    Uri apiOrigin,
    SessionCookieName cookie,
    String value,
  ) async {
    _values[_key(apiOrigin, cookie)] = value;
  }

  @override
  Future<void> delete(Uri apiOrigin, SessionCookieName cookie) async {
    _values.remove(_key(apiOrigin, cookie));
  }
}

class NoopSessionCookieStore implements SessionCookieStore {
  const NoopSessionCookieStore();

  @override
  Future<String?> read(Uri apiOrigin, SessionCookieName cookie) async => null;

  @override
  Future<void> write(
    Uri apiOrigin,
    SessionCookieName cookie,
    String value,
  ) async {}

  @override
  Future<void> delete(Uri apiOrigin, SessionCookieName cookie) async {}
}
