import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import 'session_cookie_client.dart';
import 'session_cookie_store.dart';
import 'session_cookie_store_native.dart';

/// Native client with one explicit session-cookie manager.
http.Client createPlatformClient({
  required String baseUrl,
  http.Client? inner,
  SessionCookieStore? cookieStore,
}) => SessionCookieClient(
  baseUrl: baseUrl,
  inner: inner ?? IOClient(),
  store: cookieStore ?? createNativeSessionCookieStore(),
);
