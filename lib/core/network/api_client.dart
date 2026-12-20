import 'dart:convert';

import 'package:http/http.dart' as http;

import 'http_client_factory.dart';
import 'session_cookie_client.dart';
import 'session_cookie_store.dart';

bool _isRedirectStatus(int statusCode) =>
    statusCode == 300 ||
    statusCode == 301 ||
    statusCode == 302 ||
    statusCode == 303 ||
    statusCode == 305 ||
    statusCode == 307 ||
    statusCode == 308;

/// Exception thrown when an API request fails.
class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.message,
    this.errors,
    this.detail,
    this.redirectLocation,
  });

  final int statusCode;
  final String message;
  final Map<String, dynamic>? errors;
  final String? detail;
  final String? redirectLocation;

  bool get isLoginRedirect {
    if (statusCode != 302 || redirectLocation == null) return false;
    final path = Uri.tryParse(redirectLocation!)?.path.toLowerCase() ?? '';
    return path.endsWith('/accounts/login/') || path == '/login/';
  }

  factory ApiException.fromResponse(http.Response response) {
    final statusCode = response.statusCode;
    if (_isRedirectStatus(statusCode)) {
      final location = response.headers['location'];
      final locationText = location == null ? '' : ' Tujuan: $location.';
      return ApiException(
        statusCode: statusCode,
        message:
            'Backend API mengembalikan redirect HTTP $statusCode.$locationText '
            'Redirect tidak diikuti. Periksa API_BASE_URL dan status sesi login.',
        redirectLocation: location,
      );
    }

    var message = 'Terjadi kesalahan pada server ($statusCode).';
    Map<String, dynamic>? errors;
    String? detail;

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        if (decoded['detail'] is String) {
          detail = decoded['detail'] as String;
          message = detail;
        } else if (decoded['errors'] is Map<String, dynamic>) {
          errors = decoded['errors'] as Map<String, dynamic>;
          final messages = <String>[];

          for (final entry in errors.entries) {
            final field = entry.key;
            final val = entry.value;
            if (val is List && val.isNotEmpty) {
              for (final item in val) {
                if (item is Map && item['message'] != null) {
                  messages.add('$field: ${item['message']}');
                } else if (item is String) {
                  messages.add('$field: $item');
                }
              }
            } else if (val is String) {
              messages.add('$field: $val');
            }
          }

          if (messages.isNotEmpty) {
            message = messages.join('\n');
          }
        } else {
          final messages = <String>[];
          for (final entry in decoded.entries) {
            final value = entry.value;
            if (value is List) {
              for (final item in value) {
                if (item is String) {
                  messages.add('${entry.key}: $item');
                }
              }
            } else if (value is String) {
              messages.add('${entry.key}: $value');
            }
          }
          if (messages.isNotEmpty) message = messages.join('\n');
        }
      }
    } catch (_) {
      // Fallback message by status code if JSON parsing fails
      if (statusCode == 401) {
        message = 'Username atau kata sandi tidak valid.';
      } else if (statusCode == 403) {
        message = 'Akses ditolak atau token CSRF tidak valid.';
      } else if (statusCode == 404) {
        message = 'Data yang diminta tidak ditemukan.';
      } else if (statusCode >= 500) {
        message = 'Server mengalami masalah internal ($statusCode).';
      }
    }

    return ApiException(
      statusCode: statusCode,
      message: message,
      errors: errors,
      detail: detail,
    );
  }

  @override
  String toString() => message;
}

enum SessionCookieCleanupStatus { cleared, browserManaged }

/// HTTP client tailored for Django REST Framework with session auth and CSRF protection.
/// Supports Flutter Web cross-origin cookies via BrowserClient with credentials enabled.
class ApiClient {
  ApiClient({
    String? baseUrl,
    http.Client? client,
    SessionCookieStore? cookieStore,
  }) : baseUrl = _resolveBaseUrl(baseUrl),
       _client = createClient(
         baseUrl: _resolveBaseUrl(baseUrl),
         inner: client,
         cookieStore: cookieStore,
       );

  static String _resolveBaseUrl(String? baseUrl) =>
      baseUrl ??
      const String.fromEnvironment(
        'API_BASE_URL',
        defaultValue: 'https://muhammad-fayadh51-greenloop.pws.cs.ui.ac.id',
      );

  final String baseUrl;
  final http.Client _client;
  String? _csrfToken;

  /// Wait until a native session cookie has been restored before making calls.
  Future<void> initialize() async {
    final client = _client;
    if (client is SessionCookieClient) await client.initialize();
  }

  /// Remove persisted native session and CSRF cookies.
  Future<SessionCookieCleanupStatus> clearSessionCookie() async {
    final client = _client;
    if (client is SessionCookieClient) {
      await client.clearSessionCookie();
      return SessionCookieCleanupStatus.cleared;
    }
    return SessionCookieCleanupStatus.browserManaged;
  }

  /// Retry native cookie persistence after a response was received but secure
  /// storage temporarily failed. Browser cookies remain browser-managed.
  Future<void> persistSessionCookies() async {
    final client = _client;
    if (client is SessionCookieClient) await client.persistPendingCookies();
  }

  String? get csrfToken => _csrfToken;

  /// Update or store a known CSRF token (e.g. from login/register response).
  void updateCsrfToken(String? token) {
    if (token != null && token.isNotEmpty) {
      _csrfToken = token;
    }
  }

  /// Clear the stored CSRF token (e.g. on logout).
  void clearCsrfToken() {
    _csrfToken = null;
  }

  Uri _buildUri(String path) {
    final cleanBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final cleanPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$cleanBase$cleanPath');
  }

  void _throwIfRedirect(http.Response response) {
    if (_isRedirectStatus(response.statusCode)) {
      throw ApiException.fromResponse(response);
    }
  }

  /// Fetch a CSRF token from the backend bootstrap endpoint `/api/auth/csrf/`.
  Future<String> fetchCsrfToken({bool force = false}) async {
    if (_csrfToken != null && !force) {
      return _csrfToken!;
    }

    final uri = _buildUri('/api/auth/csrf/');
    late final http.Response response;
    try {
      response = await _client.get(
        uri,
        headers: const {'Accept': 'application/json'},
      );
    } on http.ClientException catch (error) {
      throw ApiException(
        statusCode: 0,
        message:
            'Tidak dapat menyelesaikan request ke server ($uri). Pastikan '
            'API_BASE_URL langsung menunjuk ke URL final backend karena '
            'redirect tidak diikuti. Periksa juga koneksi dan konfigurasi CORS. '
            'Detail: ${error.message}',
      );
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> && decoded['csrf_token'] is String) {
        _csrfToken = decoded['csrf_token'] as String;
        return _csrfToken!;
      }
    }

    throw ApiException.fromResponse(response);
  }

  void _extractCsrfFromResponse(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> && decoded['csrf_token'] is String) {
        _csrfToken = decoded['csrf_token'] as String;
      }
    } catch (_) {
      // Body may not be JSON, ignore.
    }
  }

  /// Perform a GET request.
  Future<http.Response> get(String path, {Map<String, String>? headers}) async {
    final uri = _buildUri(path);
    final mergedHeaders = {'Accept': 'application/json', ...?headers};

    final response = await _client.get(uri, headers: mergedHeaders);
    _throwIfRedirect(response);
    return response;
  }

  /// Perform a POST request. Automatically retrieves and attaches `X-CSRFToken`
  /// when [requireCsrf] is true, and updates the stored CSRF token if returned.
  Future<http.Response> post(
    String path, {
    Object? body,
    Map<String, String>? headers,
    bool requireCsrf = true,
  }) async {
    final uri = _buildUri(path);

    String? token;
    if (requireCsrf) {
      token = await fetchCsrfToken();
    }

    final mergedHeaders = {
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=UTF-8',
      'X-CSRFToken': ?token,
      ...?headers,
    };

    final payload = body is String || body == null
        ? body as String?
        : jsonEncode(body);
    var response = await _client.post(
      uri,
      headers: mergedHeaders,
      body: payload,
    );
    if (requireCsrf && response.statusCode == 403) {
      token = await fetchCsrfToken(force: true);
      response = await _client.post(
        uri,
        headers: {...mergedHeaders, 'X-CSRFToken': token},
        body: payload,
      );
    }

    _throwIfRedirect(response);
    _extractCsrfFromResponse(response);
    return response;
  }

  /// POST form-encoded fields for legacy Django views that read request.POST.
  Future<http.Response> postForm(
    String path, {
    required Map<String, String> fields,
    bool requireCsrf = true,
  }) async {
    final uri = _buildUri(path);
    var token = requireCsrf ? await fetchCsrfToken() : null;

    Future<http.Response> sendRequest() => _client.post(
      uri,
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
        'X-CSRFToken': ?token,
      },
      body: fields,
    );

    var response = await sendRequest();
    if (requireCsrf && response.statusCode == 403) {
      token = await fetchCsrfToken(force: true);
      response = await sendRequest();
    }
    _throwIfRedirect(response);
    _extractCsrfFromResponse(response);
    return response;
  }

  /// Send a multipart POST containing one upload and CSRF protection.
  Future<http.Response> postMultipart(
    String path, {
    required Map<String, String> fields,
    required String fileField,
    required List<int> fileBytes,
    required String filename,
    bool requireCsrf = true,
  }) async {
    final uri = _buildUri(path);
    var token = requireCsrf ? await fetchCsrfToken() : null;

    Future<http.Response> sendRequest() async {
      final request = http.MultipartRequest('POST', uri)
        ..headers.addAll({
          'Accept': 'application/json',
          'X-CSRFToken': ?token,
        })
        ..fields.addAll(fields)
        ..files.add(
          http.MultipartFile.fromBytes(
            fileField,
            fileBytes,
            filename: filename,
          ),
        );
      final streamedResponse = await _client.send(request);
      return http.Response.fromStream(streamedResponse);
    }

    var response = await sendRequest();
    if (requireCsrf && response.statusCode == 403) {
      token = await fetchCsrfToken(force: true);
      response = await sendRequest();
    }
    _throwIfRedirect(response);
    _extractCsrfFromResponse(response);
    return response;
  }

  /// Perform a PATCH request with CSRF token and JSON headers.
  Future<http.Response> patch(
    String path, {
    Object? body,
    Map<String, String>? headers,
    bool requireCsrf = true,
  }) async {
    final uri = _buildUri(path);

    String? token;
    if (requireCsrf) {
      token = await fetchCsrfToken();
    }

    final mergedHeaders = {
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=UTF-8',
      'X-CSRFToken': ?token,
      ...?headers,
    };

    final payload = body is String || body == null
        ? body as String?
        : jsonEncode(body);
    var response = await _client.patch(
      uri,
      headers: mergedHeaders,
      body: payload,
    );
    if (requireCsrf && response.statusCode == 403) {
      // A 403 can happen when Django rotated the cookie after an existing
      // session was established. Refresh once and retry with the matching token.
      token = await fetchCsrfToken(force: true);
      response = await _client.patch(
        uri,
        headers: {...mergedHeaders, 'X-CSRFToken': token},
        body: payload,
      );
    }

    _throwIfRedirect(response);
    _extractCsrfFromResponse(response);
    return response;
  }

  /// Perform a DELETE request with CSRF token support.
  Future<http.Response> delete(
    String path, {
    Object? body,
    Map<String, String>? headers,
    bool requireCsrf = true,
  }) async {
    final uri = _buildUri(path);

    String? token;
    if (requireCsrf) {
      token = await fetchCsrfToken();
    }

    final mergedHeaders = {
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json; charset=UTF-8',
      'X-CSRFToken': ?token,
      ...?headers,
    };

    final payload = body is String || body == null
        ? body as String?
        : jsonEncode(body);
    var response = await _client.delete(
      uri,
      headers: mergedHeaders,
      body: payload,
    );
    if (requireCsrf && response.statusCode == 403) {
      token = await fetchCsrfToken(force: true);
      response = await _client.delete(
        uri,
        headers: {...mergedHeaders, 'X-CSRFToken': token},
        body: payload,
      );
    }
    _throwIfRedirect(response);
    return response;
  }

  /// Close the underlying HTTP client.
  void close() {
    _client.close();
  }
}
