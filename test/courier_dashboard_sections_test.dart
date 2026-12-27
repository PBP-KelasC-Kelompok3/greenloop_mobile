import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/features/courier/presentation/courier_page.dart';

import 'courier_test_support.dart';
import 'test_helpers.dart';

void main() {
  testWidgets('bagian statistik menampilkan grafik dan mengganti rentang', (
    tester,
  ) async {
    final requests = <dynamic>[];
    await tester.pumpWidget(
      MaterialApp(
        home: CourierDashboardPage(
          authService: testCourierAuthService(requests: requests.cast()),
        ),
      ),
    );
    await pumpFrames(tester, count: 12);

    expect(find.text('Limbah terkumpul minggu ini'), findsOneWidget);
    expect(find.text('Per Bulan'), findsOneWidget);

    await tester.tap(find.text('Per Minggu'));
    await pumpFrames(tester, count: 12);

    expect(
      requests.any((request) => request.url.queryParameters['periode'] == '7'),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });
}
