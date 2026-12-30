import 'dart:convert';

import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/features/auth/services/auth_service.dart';
import 'package:greenloop_mobile/features/courier/data/courier_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

CourierStop testCourierStop({
  int id = 1,
  String code = 'PK-0001',
  String status = 'scheduled',
  double estimatedKg = 12,
}) => CourierStop(
  id: id,
  code: code,
  name: 'Mitra Uji',
  address: 'Jl. Uji No. 1, Depok',
  slot: '08.00–10.00',
  estimatedKg: estimatedKg,
  actualKg: status == 'done' ? 11.5 : null,
  vehicle: 'Pickup Bak',
  status: status,
  photoNote: 'Foto terverifikasi admin',
  photoUrl: '/media/pickup.jpg',
  latitude: -6.4,
  longitude: 106.8,
);

CourierPlan testCourierPlan({List<CourierStop>? stops}) => CourierPlan(
  stops: stops ?? [testCourierStop()],
  isOnDuty: true,
  isApproved: true,
  plateNumber: 'B 1234 KZT',
  vehicleType: 'Pickup Bak',
  targetId: 1,
  targetName: 'Mitra Uji',
  routeSummary: '2 titik · 4 km',
  origin: const [-6.41, 106.79],
  directions: const [
    {'text': 'Belok kiri', 'distance': '200 m', 'icon': 'arrow-left'},
  ],
  navigation: const {'instruction': 'Belok kiri', 'target': 'Mitra Uji'},
  geometry: const [
    [-6.41, 106.79],
    [-6.4, 106.8],
  ],
  weather: const CourierWeather(
    temperature: 29,
    description: 'Cerah',
    icon: 'sun',
    isRaining: false,
  ),
  locationNote: 'Lokasi uji',
);

class FakeCourierService extends CourierService {
  FakeCourierService({
    CourierPlan? plan,
    this.historyData,
    this.recapData,
    this.profileData,
    this.historyError,
  }) : plan = plan ?? testCourierPlan(),
       super(ApiClient(), null);

  CourierPlan plan;
  Map<String, dynamic>? historyData;
  Map<String, dynamic>? recapData;
  Map<String, dynamic>? profileData;
  String? historyError;
  String? lastHistoryFilter;
  String? lastRecapPeriod;
  String? lastRecapQuery;
  int lastRecapPage = 1;

  @override
  Future<CourierPlan> fetchPlan({
    double? latitude,
    double? longitude,
    bool? dutyOverride,
  }) async => plan;

  @override
  Future<Map<String, dynamic>> fetchHistory({
    String filter = 'all',
    String date = '',
  }) async {
    lastHistoryFilter = filter;
    final error = historyError;
    if (error != null) throw ApiException(statusCode: 503, message: error);
    return historyData ??
        {
          'ok': true,
          'items': <Map<String, dynamic>>[],
          'counts': <String, int>{'all': 0},
        };
  }

  @override
  Future<Map<String, dynamic>> fetchRecap({
    String period = 'month',
    String query = '',
    int page = 1,
    String start = '',
    String end = '',
  }) async {
    lastRecapPeriod = period;
    lastRecapQuery = query;
    lastRecapPage = page;
    return recapData ??
        {
          'ok': true,
          'summary': {'total_kg': 0, 'count': 0, 'points': 0},
          'items': <Map<String, dynamic>>[],
          'pagination': {'pages': 1},
        };
  }

  @override
  Future<void> changePassword(Map<String, dynamic> data) async {}

  @override
  Future<Map<String, dynamic>> fetchCourierProfile() async =>
      profileData ??
      {
        'ok': true,
        'data': {
          'display_name': 'Kurir Uji',
          'full_name': 'Kurir Uji',
          'username': 'kurir_uji',
          'email': 'kurir@example.test',
          'plate_number': 'B 1234 KZT',
          'vehicle_label': 'Pickup Bak',
          'vehicle_type': 'pickup_bak',
          'duty_label': 'Sedang Bertugas',
          'is_approved': true,
        },
        'joined': '2026-01-02',
      };
}

const testCourierPlanJson = <String, dynamic>{
  'courier': {
    'is_on_duty': true,
    'is_approved': true,
    'plate_number': 'B 1234 KZT',
    'vehicle_type': 'Pickup Bak',
  },
  'targetId': 1,
  'targetName': 'Mitra Uji',
  'stops': [
    {
      'id': 1,
      'code': 'PK-0001',
      'name': 'Mitra Uji',
      'address': 'Jl. Uji No. 1, Depok',
      'slot': '08.00–10.00',
      'estKg': 12,
      'actualKg': null,
      'vehicle': 'Pickup Bak',
      'status': 'scheduled',
      'photoNote': 'Foto terverifikasi admin',
      'lat': -6.4,
      'lng': 106.8,
    },
  ],
  'route': {
    'summary': '2 titik · 4 km',
    'geometry': [
      [-6.41, 106.79],
      [-6.4, 106.8],
    ],
  },
  'origin': {'lat': -6.41, 'lng': 106.79},
  'directions': [
    {'text': 'Belok kiri', 'distance': '200 m', 'icon': 'arrow-left'},
  ],
  'navigation': {'instruction': 'Belok kiri', 'target': 'Mitra Uji'},
  'weather': {'temperature': 29, 'text': 'Cerah', 'icon': 'sun', 'rain': false},
  'locationNote': 'Lokasi uji',
};

AuthService testCourierAuthService({List<http.Request>? requests}) =>
    AuthService(
      apiClient: ApiClient(
        client: MockClient((request) async {
          requests?.add(request);
          if (request.url.path == '/api/courier/route/data/') {
            return http.Response.bytes(
              utf8.encode(
                jsonEncode({'ok': true, 'plan': testCourierPlanJson}),
              ),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/auth/profile/') {
            return http.Response(
              jsonEncode({
                'user': {'id': 1, 'username': 'kurir_uji'},
                'role': 'courier',
                'courier_profile': {
                  'plate_number': 'B 1234 KZT',
                  'vehicle_type': 'Pickup Bak',
                  'is_approved': true,
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/courier/dashboard/') {
            return http.Response.bytes(
              utf8.encode(
                jsonEncode({
                  'ok': true,
                  'kpis': [
                    {'label': 'Tugas hari ini', 'value': '1'},
                    {'label': 'Selesai', 'value': '0'},
                  ],
                  'chart_title': 'Limbah terkumpul minggu ini',
                  'chart': {
                    'subtitle': '2 Des – 8 Des',
                    'bars': [
                      {'height': 50, 'label': '8 Des', 'value': '12'},
                    ],
                    'ticks': [
                      {'value': 0, 'bottom': 0},
                      {'value': 10, 'bottom': 100},
                    ],
                  },
                }),
              ),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode({'ok': true}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      ),
    );
