import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/features/courier/presentation/courier_weight_check.dart';

void main() {
  late BuildContext context;
  Future<void> open(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (value) {
          context = value;
          return const Scaffold();
        },
      ),
    ),
  );

  testWidgets('berat wajar tidak ditanyakan', (tester) async {
    await open(tester);
    expect(await confirmPickupWeight(context, weight: 10, estimate: 8), isTrue);
    // Terlalu jauh: diteruskan supaya server yang menolak dan menjelaskan.
    expect(
      await confirmPickupWeight(context, weight: 500, estimate: 8),
      isTrue,
    );
  });

  testWidgets('berat di atas estimasi ditanyakan dulu', (tester) async {
    await open(tester);
    final answer = confirmPickupWeight(context, weight: 12.5, estimate: 8);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Berat 12,5 kg lebih besar dari estimasi 8 kg.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Periksa lagi'));
    await tester.pumpAndSettle();
    expect(await answer, isFalse);
  });
}
