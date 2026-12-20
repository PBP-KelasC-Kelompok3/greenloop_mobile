import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../data/auth_models.dart';

enum SessionCheckStatus {
  authenticated,
  unauthenticated,
  storageCleanupFailed,
  unavailable,
}

class SessionCheckResult {
  const SessionCheckResult({required this.status, this.profile, this.error});

  final SessionCheckStatus status;
  final UserProfile? profile;
  final Object? error;

  bool get isAuthenticated => status == SessionCheckStatus.authenticated;
}

enum LogoutStatus { success, serverFailure, storageFailure }

class LogoutResult {
  const LogoutResult({
    required this.serverSucceeded,
    required this.cookieCleanupStatus,
    this.serverError,
    this.storageError,
  });

  final bool serverSucceeded;
  final SessionCookieCleanupStatus cookieCleanupStatus;
  final Object? serverError;
  final Object? storageError;

  bool get localCookieCleared =>
      cookieCleanupStatus == SessionCookieCleanupStatus.cleared &&
      storageError == null;

  bool get browserManagedCookie =>
      cookieCleanupStatus == SessionCookieCleanupStatus.browserManaged;

  LogoutStatus get status {
    // Browser-managed cookies are not locally deletable by Flutter. Their
    // cleanup mode alone must never be treated as a secure-storage failure.
    if (storageError != null) return LogoutStatus.storageFailure;
    return serverSucceeded ? LogoutStatus.success : LogoutStatus.serverFailure;
  }
}

class AccountDeactivationResult {
  const AccountDeactivationResult({
    required this.cookieCleanupStatus,
    this.storageError,
  });

  final SessionCookieCleanupStatus cookieCleanupStatus;
  final Object? storageError;

  bool get localCookieCleared =>
      cookieCleanupStatus == SessionCookieCleanupStatus.cleared &&
      storageError == null;

  bool get browserManagedCookie =>
      cookieCleanupStatus == SessionCookieCleanupStatus.browserManaged;
}

/// The server accepted login/registration and returned a real profile, but
/// the follow-up CSRF bootstrap failed. Retry this step instead of submitting
/// credentials again; the profile remains private to AuthService until ready.
class SessionBootstrapException implements Exception {
  const SessionBootstrapException(this.cause);

  final Object cause;

  @override
  String toString() =>
      'Authentication succeeded, but session setup failed: $cause';
}

/// Service managing authentication lifecycle, session state, and profile requests.
/// Completely independent from UI presentation and navigation.
class AuthService {
  AuthService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;
  UserProfile? _currentUser;
  UserProfile? _pendingBootstrapProfile;
  Future<UserProfile>? _sessionBootstrapFuture;
  Future<SessionCheckResult>? _sessionCheckFuture;

  /// Notifier for listening to user auth state changes.
  final ValueNotifier<UserProfile?> currentUserNotifier =
      ValueNotifier<UserProfile?>(null);

  ApiClient get apiClient => _apiClient;

  UserProfile? get currentUser => _currentUser;

  bool get isAuthenticated => _currentUser != null;

  Future<void> initialize() => _apiClient.initialize();

  void _setCurrentUser(UserProfile? profile) {
    _currentUser = profile;
    currentUserNotifier.value = profile;
  }

  /// Check whether an existing Django session is valid by calling GET /api/auth/profile/.
  /// Reuses in-flight or completed futures to avoid duplicate calls during startup.
  Future<SessionCheckResult> checkSession({bool force = false}) {
    if (_sessionCheckFuture != null && !force) {
      return _sessionCheckFuture!;
    }
    _sessionCheckFuture = _performSessionCheck();
    return _sessionCheckFuture!;
  }

  Future<SessionCheckResult> _performSessionCheck() async {
    try {
      await initialize();
      if (_pendingBootstrapProfile != null) {
        await _runPendingSessionBootstrap();
      }
      final profile = await fetchProfile();
      return SessionCheckResult(
        status: SessionCheckStatus.authenticated,
        profile: profile,
      );
    } on ApiException catch (e) {
      if (_isUnauthenticated(e)) {
        final cleanupError = await _clearLocalSession();
        return SessionCheckResult(
          status: cleanupError == null
              ? SessionCheckStatus.unauthenticated
              : SessionCheckStatus.storageCleanupFailed,
          error: cleanupError,
        );
      }
      return SessionCheckResult(
        status: SessionCheckStatus.unavailable,
        error: e,
      );
    } catch (error) {
      // Network, timeout, and storage failures do not prove session expiry.
      return SessionCheckResult(
        status: SessionCheckStatus.unavailable,
        error: error,
      );
    }
  }

  bool _isUnauthenticated(ApiException error) =>
      error.statusCode == 401 ||
      (error.statusCode == 403 &&
          error.detail?.toLowerCase().contains(
                'authentication credentials were not provided',
              ) ==
              true);

  Future<Object?> _clearLocalSession() async {
    _setCurrentUser(null);
    _pendingBootstrapProfile = null;
    _sessionBootstrapFuture = null;
    _apiClient.clearCsrfToken();
    Object? cleanupError;
    try {
      await _apiClient.clearSessionCookie();
    } catch (error) {
      cleanupError = error;
    }
    _sessionCheckFuture = Future.value(
      SessionCheckResult(
        status: cleanupError == null
            ? SessionCheckStatus.unauthenticated
            : SessionCheckStatus.storageCleanupFailed,
        error: cleanupError,
      ),
    );
    return cleanupError;
  }

  /// Authenticate an existing user with username and password.
  /// DRF login returns status 200, rotated CSRF token, and user profile data.
  Future<UserProfile> login({
    required String username,
    required String password,
  }) async {
    if (_pendingBootstrapProfile != null) {
      throw const SessionBootstrapException(
        'Session setup is pending; retry it before authenticating again.',
      );
    }
    final response = await _apiClient.post(
      '/api/auth/login/',
      body: {'username': username, 'password': password},
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final authResponse = AuthResponse.fromJson(decoded);
      return _finishAuthentication(authResponse.profile);
    }

    throw ApiException.fromResponse(response);
  }

  /// Register a new user account with role-specific fields.
  /// On success, DRF automatically starts an authenticated session and returns 201.
  Future<UserProfile> register({required Map<String, dynamic> data}) async {
    if (_pendingBootstrapProfile != null) {
      throw const SessionBootstrapException(
        'Session setup is pending; retry it before authenticating again.',
      );
    }
    final response = await _apiClient.post('/api/auth/register/', body: data);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final authResponse = AuthResponse.fromJson(decoded);
      return _finishAuthentication(authResponse.profile);
    }

    throw ApiException.fromResponse(response);
  }

  Future<UserProfile> _finishAuthentication(UserProfile profile) {
    _pendingBootstrapProfile = profile;
    _sessionCheckFuture = null;
    _setCurrentUser(null);
    return _runPendingSessionBootstrap();
  }

  Future<UserProfile> _runPendingSessionBootstrap() {
    final running = _sessionBootstrapFuture;
    if (running != null) return running;

    final profile = _pendingBootstrapProfile;
    if (profile == null) {
      return Future<UserProfile>.error(
        StateError('There is no pending authenticated session to resume.'),
      );
    }

    late final Future<UserProfile> future;
    future = _performSessionBootstrap(profile);
    _sessionBootstrapFuture = future;
    void clearCompletedFuture() {
      if (identical(_sessionBootstrapFuture, future)) {
        _sessionBootstrapFuture = null;
      }
    }

    // Clear on both success and failure while returning the same future to all
    // concurrent callers. A failed attempt leaves the pending profile intact.
    future.then<void>(
      (_) => clearCompletedFuture(),
      onError: (Object _, StackTrace _) => clearCompletedFuture(),
    );
    return future;
  }

  Future<UserProfile> _performSessionBootstrap(UserProfile profile) async {
    late final UserProfile verifiedProfile;
    try {
      // A successful login response may have supplied cookies whose secure
      // storage write failed. Retry it before and after CSRF bootstrap so that
      // authenticated state is not published without durable native cookies.
      await _apiClient.persistSessionCookies();
      // Login and registration rotate Django's CSRF secret.
      await _apiClient.fetchCsrfToken(force: true);
      await _apiClient.persistSessionCookies();

      // The CSRF endpoint is intentionally public, so a successful response
      // alone does not prove Django accepted the new session cookie. Confirm
      // authentication through the protected profile endpoint before exposing
      // the account as signed in to checkout and other protected APIs.
      final sessionResponse = await _apiClient.get('/api/auth/profile/');
      if (sessionResponse.statusCode < 200 ||
          sessionResponse.statusCode >= 300) {
        throw ApiException.fromResponse(sessionResponse);
      }
      verifiedProfile = UserProfile.fromJson(
        jsonDecode(sessionResponse.body) as Map<String, dynamic>,
      );
    } catch (error) {
      throw SessionBootstrapException(error);
    }

    // Logout or an invalid session check may have cleared/replaced this
    // pending profile while the request was in flight. Never resurrect it.
    if (!identical(_pendingBootstrapProfile, profile)) {
      throw SessionBootstrapException(
        StateError('The pending session changed while bootstrap was running.'),
      );
    }
    _pendingBootstrapProfile = null;
    _setCurrentUser(verifiedProfile);
    _sessionCheckFuture = Future.value(
      SessionCheckResult(
        status: SessionCheckStatus.authenticated,
        profile: verifiedProfile,
      ),
    );
    return verifiedProfile;
  }

  /// Retry only CSRF setup after the server already accepted authentication.
  /// No credential or second login/register request is made.
  Future<UserProfile> retrySessionBootstrap() => _runPendingSessionBootstrap();

  /// Terminate the active session via POST /api/auth/logout/.
  Future<LogoutResult> logout() async {
    Object? serverError;
    var serverSucceeded = false;
    try {
      final response = await _apiClient.post(
        '/api/auth/logout/',
        body: const <String, dynamic>{},
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        serverError = ApiException.fromResponse(response);
      } else {
        serverSucceeded = true;
      }
    } catch (error) {
      serverError = error;
    }

    _setCurrentUser(null);
    _pendingBootstrapProfile = null;
    _sessionBootstrapFuture = null;
    _apiClient.clearCsrfToken();
    Object? storageError;
    var cookieCleanupStatus = SessionCookieCleanupStatus.cleared;
    try {
      cookieCleanupStatus = await _apiClient.clearSessionCookie();
    } catch (error) {
      storageError = error;
    }
    _sessionCheckFuture = Future.value(
      const SessionCheckResult(status: SessionCheckStatus.unauthenticated),
    );

    return LogoutResult(
      serverSucceeded: serverSucceeded,
      cookieCleanupStatus: cookieCleanupStatus,
      serverError: serverError,
      storageError: storageError,
    );
  }

  /// Deactivate the current account via DELETE /api/auth/profile/.
  /// Local session state is cleared only after the server confirms success.
  Future<AccountDeactivationResult> deleteAccount({
    required String password,
  }) async {
    final response = await _apiClient.delete(
      '/api/auth/profile/',
      body: {'password': password},
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException.fromResponse(response);
    }

    _setCurrentUser(null);
    _pendingBootstrapProfile = null;
    _sessionBootstrapFuture = null;
    _apiClient.clearCsrfToken();
    Object? storageError;
    var cookieCleanupStatus = SessionCookieCleanupStatus.cleared;
    try {
      cookieCleanupStatus = await _apiClient.clearSessionCookie();
    } catch (error) {
      storageError = error;
    }
    _sessionCheckFuture = Future.value(
      const SessionCheckResult(status: SessionCheckStatus.unauthenticated),
    );

    return AccountDeactivationResult(
      cookieCleanupStatus: cookieCleanupStatus,
      storageError: storageError,
    );
  }

  /// Fetch the current authenticated user's profile from GET /api/auth/profile/.
  Future<UserProfile> fetchProfile() async {
    final response = await _apiClient.get('/api/auth/profile/');

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final profile = UserProfile.fromJson(decoded);
      _setCurrentUser(profile);
      return _currentUser!;
    }

    throw ApiException.fromResponse(response);
  }

  /// Partially update profile fields via PATCH /api/auth/profile/.
  Future<UserProfile> updateProfile(Map<String, dynamic> data) async {
    final response = await _apiClient.patch('/api/auth/profile/', body: data);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final updatedProfile = UserProfile.fromJson(decoded);
      _setCurrentUser(updatedProfile);
      return _currentUser!;
    }

    throw ApiException.fromResponse(response);
  }

  /// Dispose resources when service is destroyed.
  void dispose() {
    currentUserNotifier.dispose();
  }
}

/// Global shared instance for the application.
final AuthService defaultAuthService = AuthService();
