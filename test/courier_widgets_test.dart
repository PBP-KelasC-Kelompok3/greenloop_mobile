import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/features/courier/presentation/courier_page.dart';

import 'courier_test_support.dart';
import 'test_helpers.dart';

void main() {
  testWidgets('preview dashboard menggambar peta dan ringkasan titik', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CourierDashboardPage(authService: testCourierAuthService()),
      ),
    );
    await pumpFrames(tester, count: 12);
    await tester.drag(find.byType(ListView).first, const Offset(0, -1400));
    await pumpFrames(tester);

    expect(find.text('0 dari 1 titik selesai · Depok'), findsOneWidget);
    expect(find.text('Berikutnya · 08.00–10.00'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter != null,
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
  });
}
