import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/features/courier/presentation/courier_secondary_pages.dart';

import 'courier_test_support.dart';
import 'test_helpers.dart';

void main() {
  testWidgets('halaman pendukung menampilkan aksi coba lagi saat API gagal', (
    tester,
  ) async {
    final service = FakeCourierService(historyError: 'Server sedang sibuk.');

    await tester.pumpWidget(
      MaterialApp(home: CourierHistoryPage(service: service)),
    );
    await pumpFrames(tester);

    expect(find.text('Server sedang sibuk.'), findsWidgets);
    service.historyError = null;
    await tester.tap(find.text('Coba lagi'));
    await pumpFrames(tester);

    expect(find.text('Tidak ada riwayat untuk filter ini.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
