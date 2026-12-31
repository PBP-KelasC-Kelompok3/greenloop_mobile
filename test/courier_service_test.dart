import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/core/network/api_client.dart';
import 'package:greenloop_mobile/features/courier/data/courier_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'courier_test_support.dart';

void main() {
  test('fetchPlan mengirim lokasi dan memetakan tugas dari API', () async {
    http.Request? received;
    final service = CourierService(
      ApiClient(
        client: MockClient((request) async {
          received = request;
          return http.Response.bytes(
            Uint8List.fromList(
              utf8.encode(
                jsonEncode({'ok': true, 'plan': testCourierPlanJson}),
              ),
            ),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      ),
      null,
    );

    final plan = await service.fetchPlan(latitude: -6.2, longitude: 106.8);

    expect(received!.url.path, '/api/courier/route/data/');
    expect(received!.url.queryParameters, {'lat': '-6.2', 'lng': '106.8'});
    expect(plan.stops.single.code, 'PK-0001');
    expect(plan.stops.single.estimatedKg, 12);
    expect(plan.directions.single['text'], 'Belok kiri');
  });

  test('startPickup mengirim posisi supaya rute dari kurir tetap ada', () async {
    final bodies = <Map<String, String>>[];
    final service = CourierService(
      ApiClient(
        client: MockClient((request) async {
          if (request.url.path.endsWith('/start/')) {
            bodies.add(request.bodyFields);
          }
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'ok': true,
                'csrf_token': 'token',
                'plan': testCourierPlanJson,
              }),
            ),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      ),
      null,
    );

    await service.startPickup(7, latitude: -7.2575, longitude: 112.7521);
    await service.startPickup(7);

    expect(bodies.first, containsPair('lat', '-7.2575'));
    expect(bodies.first, containsPair('lng', '112.7521'));
    expect(bodies.last.containsKey('lat'), isFalse);
  });

  test('weather memetakan label lokasi dari API', () {
    final weather = CourierWeather.fromJson({
      'location': 'Lokasi saat ini',
      'temperature': 28,
      'text': 'Cerah',
      'icon': 'sun',
      'rain': false,
    });

    expect(weather.location, 'Lokasi saat ini');
    expect(weather.temperature, 28);
  });

  test('fetchHistory meneruskan filter status ke API', () async {
    http.Request? received;
    final service = CourierService(
      ApiClient(
        client: MockClient((request) async {
          received = request;
          return http.Response(jsonEncode({'ok': true, 'items': []}), 200);
        }),
      ),
      null,
    );

    await service.fetchHistory(filter: 'done', date: '2026-12-09');

    expect(received!.url.path, '/api/courier/history/');
    expect(received!.url.queryParameters, {
      'filter': 'done',
      'tanggal': '2026-12-09',
    });
  });

  test('respons tanpa penanda ok ditolak dengan ApiException', () async {
    final service = CourierService(
      ApiClient(
        client: MockClient((_) async => http.Response('{"items": []}', 200)),
      ),
      null,
    );

    await expectLater(service.fetchHistory(), throwsA(isA<ApiException>()));
  });
}
