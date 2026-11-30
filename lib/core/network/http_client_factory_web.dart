import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;

import 'session_cookie_store.dart';

/// Web factory configuring [BrowserClient] with credentials enabled
/// so that cookies (sessionid and csrftoken) are sent across requests.
http.Client createPlatformClient({
  required String baseUrl,
  http.Client? inner,
  SessionCookieStore? cookieStore,
}) {
  final client = inner ?? (BrowserClient()..withCredentials = true);
  return _RedirectDisabledClient(client);
}

/// BrowserClient uses Fetch, which follows redirects by default. Keep Web's
/// request policy aligned with SessionCookieClient on native platforms.
class _RedirectDisabledClient extends http.BaseClient {
  _RedirectDisabledClient(this._inner);

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    request.followRedirects = false;
    try {
      return await _inner.send(request);
    } on http.ClientException catch (error) {
      throw http.ClientException(
        'Browser request failed with redirects disabled. If the backend '
        'responded with a redirect, set API_BASE_URL to its final HTTPS URL '
        'and canonical host. Also check network and CORS settings. '
        'Transport detail: ${error.message}',
        request.url,
      );
    }
  }

  @override
  void close() => _inner.close();
}
