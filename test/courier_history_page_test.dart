import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/features/courier/presentation/courier_secondary_pages.dart';

import 'courier_test_support.dart';
import 'test_helpers.dart';

void main() {
  testWidgets('riwayat menampilkan pickup dan memuat filter status', (
    tester,
  ) async {
    final service = FakeCourierService(
      historyData: {
        'ok': true,
        'items': [
          {
            'code': 'PK-0042',
            'date': '2026-12-09',
            'slot': '08.00–10.00',
            'partner': 'Kafe Uji',
            'area': 'Depok',
            'est_kg': 12,
            'actual_kg': 11.5,
            'vehicle': 'Pickup Bak',
            'status': 'done',
          },
        ],
        'counts': {'all': 1, 'scheduled': 0, 'ongoing': 0, 'done': 1},
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: CourierHistoryPage(service: service)),
    );
    await pumpFrames(tester);

    expect(find.text('Riwayat Penjemputan'), findsOneWidget);
    expect(find.text('PK-0042'), findsOneWidget);
    expect(find.text('Kafe Uji'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is SingleChildScrollView &&
            widget.scrollDirection == Axis.horizontal,
      ),
      findsWidgets,
    );

    await tester.tap(find.byType(ChoiceChip).at(3));
    await pumpFrames(tester);
    expect(service.lastHistoryFilter, 'done');
    expect(tester.takeException(), isNull);
  });

  testWidgets('riwayat tampil sebagai kartu di ponsel, tabel di layar lebar', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    for (final (width, tables) in [(412.0, 0), (1000.0, 1)]) {
      tester.view.physicalSize = Size(width, 1600);
      await tester.pumpWidget(
        MaterialApp(
          home: CourierHistoryPage(
            key: ValueKey(width),
            service: FakeCourierService(
              historyData: {
                'ok': true,
                'items': [
                  {
                    'code': 'PK-0042',
                    'date': '2026-12-09',
                    'slot': '08.00–10.00',
                    'partner': 'Kafe Uji',
                    'est_kg': 12,
                    'actual_kg': 11.5,
                    'vehicle': 'Pickup Bak',
                    'status': 'done',
                  },
                ],
              },
            ),
          ),
        ),
      );
      await pumpFrames(tester);
      expect(find.byType(DataTable), findsNWidgets(tables));
      expect(find.textContaining('PK-0042'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
