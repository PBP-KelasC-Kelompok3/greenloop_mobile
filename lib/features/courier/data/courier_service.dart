import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/network/api_client.dart';
import '../../auth/data/auth_models.dart';
import '../../auth/services/auth_service.dart';

/// Data access for courier routes. The plan and pickup records are always read
/// from Django; this service does not create demo route stops.
class CourierService {
  CourierService(this._api, this._courierProfile, {this._authService});

  final ApiClient _api;
  final CourierProfileData? _courierProfile;
  final AuthService? _authService;
  Future<SessionCheckResult>? _sessionRecheck;
  bool? _dutyOverride;

  /// Reconciles an API authentication failure with the app's shared session.
  /// A valid session plus a denied courier endpoint points to server-side role
  /// permissions; it must not be hidden by inventing empty route/recap data.
  Future<String> userFacingError(Object error) async {
    if (error is! ApiException) return '$error';
    final message = error.message.toLowerCase();
    final missingCredentials =
        error.statusCode == 401 ||
        (error.statusCode == 403 &&
            message.contains('authentication credentials were not provided'));
    if (!missingCredentials) return error.message;

    final authService = _authService;
    if (authService == null) {
      return 'Sesi Kurir tidak dikenali. Masuk kembali untuk memuat tugas.';
    }

    final result = await _recheckSession(authService);
    return switch (result.status) {
      SessionCheckStatus.unauthenticated =>
        'Sesi login berakhir. Masuk kembali untuk membuka fitur Kurir.',
      SessionCheckStatus.storageCleanupFailed => 
        'Sesi login berakhir, tetapi data sesi lama gagal dibersihkan. Masuk kembali untuk melanjutkan.',
      SessionCheckStatus.unavailable =>
        'Sesi login belum dapat diperiksa. Periksa koneksi lalu coba lagi.',
      SessionCheckStatus.authenticated => 
        'Akun masih login, tetapi server menolak akses endpoint Kurir. Periksa izin autentikasi endpoint Kurir di backend.',
    };
  }

  Future<SessionCheckResult> _recheckSession(AuthService authService) async {
    final existing = _sessionRecheck;
    if (existing != null) return existing;

    final check = authService.checkSession(force: true);
    _sessionRecheck = check;
    try {
      return await check;
    } finally {
      if (identical(_sessionRecheck, check)) _sessionRecheck = null;
    }
  }

  /// Safe one-time retry for reads after reconciling the shared login session.
  /// Courier GET endpoints must not silently turn auth failures into empty data.
  Future<http.Response> _get(String path) async {
    final response = await _api.get(path);
    if (response.statusCode == 403 && !_isMissingCredentials(response)) {
      // A role-specific denial can be stale during an approval/session change.
      // Reconcile once, but preserve the endpoint's original explanation even
      // when the profile request itself is unavailable.
      final authService = _authService;
      if (authService != null) await _recheckSession(authService);
      return response;
    }
    if (!_isMissingCredentials(response) || _authService == null) {
      return response;
    }

    final session = await _recheckSession(_authService);
    if (!session.isAuthenticated) {
      final message = switch (session.status) {
        SessionCheckStatus.unauthenticated =>
          'Sesi login berakhir. Masuk kembali untuk membuka fitur Kurir.',
        SessionCheckStatus.storageCleanupFailed => 'Sesi login berakhir, tetapi data sesi lama gagal dibersihkan. Masuk kembali untuk melanjutkan.',
        SessionCheckStatus.unavailable =>
          'Sesi login belum dapat diperiksa. Periksa koneksi lalu coba lagi.',
        SessionCheckStatus.authenticated => throw StateError(
          'Session status unexpectedly reported authenticated.',
        ),
      };
      throw ApiException(statusCode: response.statusCode, message: message);
    }

    final retry = await _api.get(path);
    if (_isMissingCredentials(retry)) {
      throw ApiException(
        statusCode: retry.statusCode,
        message: 'Akun masih login, tetapi server menolak akses endpoint Kurir. Periksa izin autentikasi endpoint Kurir di backend.',
      );
    }
    return retry;
  }

  bool _isMissingCredentials(http.Response response) =>
      response.statusCode == 401 ||
      (response.statusCode == 403 &&
          response.body.toLowerCase().contains(
            'authentication credentials were not provided',
          ));

  // Ambil tugas dan petunjuk rute; koordinat opsional untuk hitung ulang.
  Future<CourierPlan> fetchPlan({
    double? latitude,
    double? longitude,
    bool? dutyOverride,
  }) async {
    final query = <String, String>{};
    if (latitude != null && longitude != null) {
      query['lat'] = latitude.toString();
      query['lng'] = longitude.toString();
    }
    final path = Uri(
      path: '/api/courier/route/data/',
      queryParameters: query.isEmpty ? null : query,
    ).toString();
    final response = await _get(path);
    return _planFromResponse(
      response,
      dutyOverride: dutyOverride ?? _dutyOverride,
    );
  }

  // Endpoint rekap menerima pencarian, halaman, dan periode tanggal.
  Future<Map<String, dynamic>> fetchRecap({
    String period = 'month',
    String query = '',
    int page = 1,
    String start = '',
    String end = '',
  }) async {
    final uri = Uri(
      path: '/api/courier/recap/',
      queryParameters: {
        'period': period,
        if (query.trim().isNotEmpty) 'q': query.trim(),
        'page': '$page',
        if (start.isNotEmpty) 'start': start,
        if (end.isNotEmpty) 'end': end,
      },
    );
    return _decodeMap(await _get(uri.toString()));
  }

  // Muat KPI dan grafik dashboard untuk jumlah hari yang diminta.
  Future<Map<String, dynamic>> fetchDashboard({String range = '365'}) async {
    final uri = Uri(
      path: '/api/courier/dashboard/',
      queryParameters: {'periode': range},
    );
    return _decodeMap(await _get(uri.toString()));
  }

  // Ambil riwayat pickup dengan filter status dan tanggal opsional.
  Future<Map<String, dynamic>> fetchHistory({
    String filter = 'all',
    String date = '',
  }) async {
    final uri = Uri(
      path: '/api/courier/history/',
      queryParameters: {'filter': filter, if (date.isNotEmpty) 'tanggal': date},
    );
    return _decodeMap(await _get(uri.toString()));
  }

  // Profil diambil terpisah dari data rute agar halaman profil tetap ringan.
  Future<Map<String, dynamic>> fetchCourierProfile() async =>
      _decodeMap(await _get('/api/courier/profile/'));

  // Kirim hanya payload profil yang sudah disiapkan halaman edit.
  Future<Map<String, dynamic>> updateCourierProfile(
    Map<String, dynamic> data,
  ) async => _decodeMap(await _api.patch('/api/courier/profile/', body: data));

  // Server memvalidasi kata sandi baru dan membandingkannya dengan sandi tersimpan.
  Future<void> changePassword(Map<String, dynamic> data) async {
    _decodeMap(await _api.post('/api/courier/profile/password/', body: data));
  }

  // Unggah foto sebagai multipart karena isinya berupa berkas biner.
  Future<Map<String, dynamic>> uploadProfilePhoto({
    required List<int> bytes,
    required String filename,
  }) async => _decodeMap(
    await _api.postMultipart(
      '/api/courier/profile/photo/',
      fields: const {},
      fileField: 'profile_photo',
      fileBytes: bytes,
      filename: filename,
    ),
  );

  // Endpoint data harus mengembalikan objek JSON dengan penanda ok.
  Map<String, dynamic> _decodeMap(http.Response response) {
    final body = _decode(response);
    if (body['ok'] != true) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Respons API Kurir tidak valid.',
      );
    }
    return body;
  }

  // Simpan status bertugas, lalu ambil kembali rute terbaru.
  Future<CourierPlan> setDuty(
    bool onDuty, {
    double? latitude,
    double? longitude,
  }) async {
    final response = await _api.postForm(
      '/api/courier/duty/',
      fields: {'on_duty': onDuty ? 'true' : 'false'},
    );
    final payload = _decode(response);
    _dutyOverride = payload['is_on_duty'] as bool? ?? onDuty;
    return fetchPlan(latitude: latitude, longitude: longitude);
  }

  // Mulai pickup berdasarkan ID tugas, lalu petakan respons menjadi plan.
  // Posisi ikut dikirim supaya rute dari posisi kurir tetap tergambar.
  Future<CourierPlan> startPickup(
    int id, {
    double? latitude,
    double? longitude,
  }) async {
    final response = await _api.postForm(
      '/api/courier/route/$id/start/',
      fields: {
        if (latitude != null && longitude != null) ...{
          'lat': latitude.toString(),
          'lng': longitude.toString(),
        },
      },
    );
    return _planFromResponse(response, dutyOverride: _dutyOverride);
  }

  // Mode demo: ambil satu pickup yang sudah disetujui dan belum dikerjakan.
  Future<CourierPlan> takeDemoPickup() async {
    final response = await _api.postForm(
      '/api/courier/route/demo/take/',
      fields: const {},
    );
    final plan = _planFromResponse(response, dutyOverride: true);
    // Server menandai kurir sedang bertugas saat mengambil penjemputan.
    _dutyOverride = true;
    return plan;
  }

  // Kirim berat aktual dan koordinat sebagai bukti penyelesaian pickup.
  Future<CourierPlan> finishPickup({
    required int id,
    required String weightKg,
    double? latitude,
    double? longitude,
  }) async {
    final response = await _api.postForm(
      '/api/courier/route/$id/finish/',
      fields: {
        'weight_kg': weightKg,
        if (latitude != null && longitude != null) ...{
          'lat': latitude.toString(),
          'lng': longitude.toString(),
        },
      },
    );
    return _planFromResponse(response, dutyOverride: _dutyOverride);
  }

  // Pastikan respons server berisi plan valid sebelum dipetakan ke model.
  CourierPlan _planFromResponse(http.Response response, {bool? dutyOverride}) {
    final body = _decode(response);
    final payload = body['plan'];
    if (payload is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: 502,
        message: 'Server tidak mengirim data rute Kurir yang valid.',
      );
    }
    return CourierPlan.fromJson(
      payload,
      courierProfile: _courierProfile,
      dutyOverride: dutyOverride,
    );
  }

  Map<String, dynamic> _decode(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> &&
          response.statusCode >= 200 &&
          response.statusCode < 300 &&
          decoded['ok'] != false) {
        return decoded;
      }
      if (decoded is Map<String, dynamic>) {
        final errors = decoded['errors'];
        if (errors is Map && errors.isNotEmpty) {
          final first = errors.values.first;
          if (first is List && first.isNotEmpty) {
            throw ApiException(
              statusCode: response.statusCode,
              message: '${first.first}',
            );
          }
        }
      }
    } on ApiException {
      rethrow;
    } catch (_) {
      // Let the common API exception choose a status-specific fallback.
    }
    throw ApiException.fromResponse(response);
  }
}

/// Data status kurir, rute, navigasi, dan daftar pickup dari API.
class CourierPlan {
  const CourierPlan({
    required this.stops,
    required this.isOnDuty,
    required this.isApproved,
    required this.plateNumber,
    required this.vehicleType,
    this.targetId,
    this.weather,
    this.geometry = const [],
    this.targetName,
    this.routeSummary,
    this.origin,
    this.directions = const [],
    this.navigation,
    this.boundary = const [],
    this.routeDashed = false,
    this.locationNote,
    this.demoMode = false,
  });

  final List<CourierStop> stops;
  final bool isOnDuty;
  final bool isApproved;
  final String plateNumber;
  final String vehicleType;
  final int? targetId;
  final CourierWeather? weather;
  final List<List<double>> geometry;
  final String? targetName;
  final String? routeSummary;
  final List<double>? origin;
  final List<Map<String, dynamic>> directions;
  final Map<String, dynamic>? navigation;
  final List<List<double>> boundary;
  final bool routeDashed;
  final String? locationNote;
  final bool demoMode;

  // Server dapat mengirim field camelCase; fallback profil menjaga status akun.
  factory CourierPlan.fromJson(
    Map<String, dynamic> json, {
    CourierProfileData? courierProfile,
    bool? dutyOverride,
  }) {
    final courier = json['courier'] is Map<String, dynamic>
        ? json['courier'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final rawStops = json['stops'] as List? ?? const [];
    return CourierPlan(
      stops: rawStops
          .whereType<Map>()
          .map((item) => CourierStop.fromJson(Map<String, dynamic>.from(item)))
          .toList(growable: false),
      isOnDuty:
          dutyOverride ??
          courier['isOnDuty'] as bool? ??
          courierProfile?.isOnDuty ??
          false,
      isApproved:
          courierProfile?.isApproved ??
          courier['isApproved'] as bool? ??
          courier['is_approved'] as bool? ??
          false,
      plateNumber: _asString(courier['plateNumber']).isNotEmpty
          ? _asString(courier['plateNumber'])
          : courierProfile?.plateNumber ?? '',
      vehicleType: _asString(courier['vehicleType']).isNotEmpty
          ? _asString(courier['vehicleType'])
          : courierProfile?.vehicleType ?? '',
      targetId: _asNullableInt(json['targetId']),
      weather: json['weather'] is Map<String, dynamic>
          ? CourierWeather.fromJson(json['weather'] as Map<String, dynamic>)
          : null,
      geometry:
          (json['route'] is Map && (json['route'] as Map)['geometry'] is List)
          ? ((json['route'] as Map)['geometry'] as List)
                .whereType<List>()
                .map((point) => point.map(_asDouble).toList())
                .toList()
          : const [],
      targetName: _asNullableString(json['targetName']),
      routeSummary: (json['route'] is Map)
          ? _asNullableString((json['route'] as Map)['summary'])
          : null,
      origin: json['origin'] is Map
          ? [
              _asDouble((json['origin'] as Map)['lat']),
              _asDouble((json['origin'] as Map)['lng']),
            ]
          : null,
      directions: (json['directions'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList(growable: false),
      navigation: json['navigation'] is Map
          ? Map<String, dynamic>.from(json['navigation'] as Map)
          : null,
      boundary: (json['boundary'] as List? ?? const [])
          .whereType<List>()
          .map((point) => point.map(_asDouble).toList(growable: false))
          .toList(growable: false),
      routeDashed:
          json['route'] is Map &&
          ((json['route'] as Map)['dashed'] as bool? ?? false),
      locationNote: _asNullableString(json['locationNote']),
      demoMode: json['demoMode'] as bool? ?? false,
    );
  }
}

class CourierWeather {
  const CourierWeather({
    required this.temperature,
    required this.description,
    required this.icon,
    required this.isRaining,
    this.location,
  });

  final int temperature;
  final String description;
  final String icon;
  final bool isRaining;
  final String? location;

  // Isi nilai cuaca default agar kartu tetap aman saat data parsial.
  factory CourierWeather.fromJson(Map<String, dynamic> json) => CourierWeather(
    temperature: _asInt(json['temperature']),
    description: _asString(json['text'], fallback: 'Cuaca tidak diketahui'),
    icon: _asString(json['icon'], fallback: 'cloud'),
    isRaining: json['rain'] as bool? ?? false,
    location: json['location'] as String?,
  );
}

/// Satu tugas penjemputan beserta status dan data beratnya.
class CourierStop {
  const CourierStop({
    required this.id,
    required this.code,
    required this.name,
    required this.address,
    required this.slot,
    required this.estimatedKg,
    required this.actualKg,
    this.pointsPerKg = 5,
    required this.vehicle,
    required this.status,
    required this.photoNote,
    this.photoUrl,
    this.latitude,
    this.longitude,
    this.isDemo = false,
  });

  final int id;
  final String code;
  final String name;
  final String address;
  final String slot;
  final double estimatedKg;
  final double? actualKg;

  /// Tarif poin per kilogram sesuai level Mitra di titik ini.
  final int pointsPerKg;

  final String vehicle;
  final String status;
  final String photoNote;
  final String? photoUrl;
  final double? latitude;
  final double? longitude;

  /// Pickup demo bisa diselesaikan tanpa verifikasi lokasi.
  final bool isDemo;

  bool get isDone => status == 'done';
  bool get isActive => status == 'active';

  // Konversi satu baris tugas API ke model yang dipakai tampilan kurir.
  factory CourierStop.fromJson(Map<String, dynamic> json) => CourierStop(
    id: _asInt(json['id']),
    code: _asString(json['code']),
    name: _asString(json['name']),
    address: _asString(json['address']),
    slot: _asString(json['slot']),
    estimatedKg: _asDouble(json['estKg']),
    actualKg: json['actualKg'] == null ? null : _asDouble(json['actualKg']),
    pointsPerKg: _asNullableInt(json['pointsPerKg']) ?? 5,
    vehicle: _asString(json['vehicle']),
    status: _asString(json['status'], fallback: 'next'),
    photoNote: _asString(json['photoNote']),
    photoUrl: _asNullableString(json['photoUrl']),
    latitude: json['lat'] == null ? null : _asDouble(json['lat']),
    longitude: json['lng'] == null ? null : _asDouble(json['lng']),
    isDemo: json['isDemo'] as bool? ?? false,
  );
}

int _asInt(dynamic value) =>
    value is num ? value.toInt() : int.tryParse('$value') ?? 0;
int? _asNullableInt(dynamic value) => value == null ? null : _asInt(value);
String _asString(dynamic value, {String fallback = ''}) =>
    value is String ? value : fallback;
String? _asNullableString(dynamic value) => value is String ? value : null;
double _asDouble(dynamic value) => value is num
    ? value.toDouble()
    : double.tryParse('$value'.replaceAll(',', '.')) ?? 0;
