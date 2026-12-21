import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/features/courier/presentation/courier_secondary_pages.dart';

import 'courier_test_support.dart';
import 'test_helpers.dart';

void main() {
  testWidgets('rekap menampilkan ringkasan dan meminta data periode terpilih', (
    tester,
  ) async {
    final service = FakeCourierService(
      recapData: {
        'ok': true,
        'summary': {'total_kg': '24,5', 'count': 2, 'points': 120},
        'period_label': 'Pekan ini',
        'filters': {'period': 'month'},
        'items': <Map<String, dynamic>>[],
        'pagination': {'pages': 1},
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: CourierRecapPage(service: service)),
    );
    await pumpFrames(tester);

    expect(find.text('Rekap Timbangan'), findsOneWidget);
    expect(find.text('24,5 kg'), findsOneWidget);
    await tester.tap(find.text('Hari ini'));
    await pumpFrames(tester);

    expect(service.lastRecapPeriod, 'today');
    await tester.tap(find.text('Minggu ini'));
    await pumpFrames(tester);

    final now = DateTime.now();
    final monday = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - DateTime.monday));
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    String date(DateTime value) =>
        '${value.day} ${months[value.month - 1]} ${value.year}';
    expect(
      find.text('${date(monday)} – ${date(monday.add(const Duration(days: 6)))}'),
      findsOneWidget,
    );
    expect(service.lastRecapPeriod, 'week');
    expect(find.text('Cari nama mitra'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
