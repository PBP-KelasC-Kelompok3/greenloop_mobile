import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/features/courier/presentation/courier_secondary_pages.dart';

import 'courier_test_support.dart';
import 'test_helpers.dart';

void main() {
  testWidgets('berat dapat disesuaikan dan tombol mengembalikan nilainya', (
    tester,
  ) async {
    String? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await Navigator.of(context).push<String>(
                  MaterialPageRoute(
                    builder: (_) => CourierFinishPickupPage(
                      stop: testCourierStop(estimatedKg: 2.5),
                    ),
                  ),
                );
              },
              child: const Text('Buka'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka'));
    await pumpFrames(tester, count: 10);
    await tester.tap(find.text('+1 kg'));
    await tester.pump();

    expect(find.text('Mitra mendapat +17 poin · 5 poin/kg'), findsOneWidget);
    await tester.tap(find.text('Konfirmasi Selesai'));
    await pumpFrames(tester, count: 10);

    expect(result, '3.5');
  });
}
