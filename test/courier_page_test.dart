import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/features/courier/presentation/courier_page.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('dashboard tanpa sesi menunjukkan pesan masuk ulang', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: CourierDashboardPage(authService: null)),
    );
    await pumpFrames(tester);

    expect(
      find.text('Sesi login Kurir tidak tersedia. Silakan masuk ulang.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
