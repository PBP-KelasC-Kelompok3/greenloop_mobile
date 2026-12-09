import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/features/courier/presentation/courier_page.dart';

import 'courier_test_support.dart';
import 'test_helpers.dart';

void main() {
  testWidgets('halaman rute menampilkan instruksi aktif dan titik pickup', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CourierDashboardPage(
          authService: testCourierAuthService(),
          mode: CourierPageMode.route,
        ),
      ),
    );
    await pumpFrames(tester, count: 12);
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await pumpFrames(tester);

    expect(find.text('Belok kiri'), findsWidgets);
    expect(find.byType(Scaffold), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
