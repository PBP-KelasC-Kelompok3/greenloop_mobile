import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'session_cookie_store.dart';

/// Stores Django cookies in Android-backed encrypted storage.
class SecureSessionCookieStore implements SessionCookieStore {
  SecureSessionCookieStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  String _key(Uri origin, SessionCookieName cookie) =>
      'greenloop.${cookie.cookieName}.${origin.scheme}.${origin.host}.${origin.port}';

  @override
  Future<String?> read(Uri apiOrigin, SessionCookieName cookie) =>
      _storage.read(key: _key(apiOrigin, cookie));

  @override
  Future<void> write(Uri apiOrigin, SessionCookieName cookie, String value) =>
      _storage.write(key: _key(apiOrigin, cookie), value: value);

  @override
  Future<void> delete(Uri apiOrigin, SessionCookieName cookie) =>
      _storage.delete(key: _key(apiOrigin, cookie));
}

SessionCookieStore createNativeSessionCookieStore() => Platform.isAndroid
    ? SecureSessionCookieStore()
    : const NoopSessionCookieStore();
