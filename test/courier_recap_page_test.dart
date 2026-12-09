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
    expect(find.text('Cari nama mitra'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
