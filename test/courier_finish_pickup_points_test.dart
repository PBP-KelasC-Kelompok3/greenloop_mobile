import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/features/courier/data/courier_service.dart';
import 'package:greenloop_mobile/features/courier/presentation/courier_secondary_pages.dart';

CourierStop _stop(double estimatedKg, {int pointsPerKg = 5}) => CourierStop(
  id: 1,
  code: 'PK-0001',
  name: 'Mitra Uji',
  address: 'Depok',
  slot: '08.00–10.00',
  estimatedKg: estimatedKg,
  actualKg: null,
  vehicle: 'Pickup Bak',
  status: 'active',
  photoNote: '',
  pointsPerKg: pointsPerKg,
);

void main() {
  testWidgets('estimasi poin memakai pembulatan ke bawah seperti backend', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: CourierFinishPickupPage(stop: _stop(2.5))),
    );

    expect(find.text('Mitra mendapat +12 poin · 5 poin/kg'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '0,1');
    await tester.pump();

    expect(find.text('Mitra mendapat +0 poin · 5 poin/kg'), findsOneWidget);
  });

  testWidgets('estimasi poin mengikuti tarif level mitra', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CourierFinishPickupPage(stop: _stop(2.5, pointsPerKg: 7)),
      ),
    );

    expect(find.text('Mitra mendapat +17 poin · 7 poin/kg'), findsOneWidget);
  });

  test('tarif per titik dibaca dari API, 5 bila server belum mengirimnya', () {
    expect(CourierStop.fromJson({'pointsPerKg': 8}).pointsPerKg, 8);
    expect(CourierStop.fromJson(const {}).pointsPerKg, 5);
  });
}
