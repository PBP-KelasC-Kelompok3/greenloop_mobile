import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/features/waste_reward/presentation/widgets/reward_common.dart';
import 'package:greenloop_mobile/features/waste_reward/presentation/widgets/reward_visuals.dart';

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(
    backgroundColor: Colors.black,
    body: Center(child: child),
  ),
);

void main() {
  testWidgets('AnimatedPoints berjalan dari nilai lama ke nilai baru', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const AnimatedPoints(value: 0)));
    await tester.pumpWidget(_wrap(const AnimatedPoints(value: 1000)));
    await tester.pump(const Duration(milliseconds: 200));

    final mid = tester.widget<Text>(find.byType(Text)).data!;
    expect(mid, isNot('0'));
    expect(mid, isNot('1.000'));

    await tester.pumpAndSettle();
    expect(find.text('1.000'), findsOneWidget);
  });

  testWidgets('LevelProgressRing menggambar progres dan persentase', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const LevelProgressRing(progress: 72)));
    await tester.pumpAndSettle();

    expect(find.text('72%'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(LevelProgressRing),
        matching: find.byType(CustomPaint),
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(_wrap(const LevelProgressRing(progress: 140)));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);
  });

  test('TicketShapeBorder punya potongan setengah lingkaran di kedua sisi', () {
    const shape = TicketShapeBorder(notchRadius: 8, notchFromBottom: 40);
    const rect = Rect.fromLTWH(0, 0, 170, 200);
    final path = shape.getOuterPath(rect);
    const notchY = 200.0 - 40;

    expect(path.contains(const Offset(85, 100)), isTrue);
    // Di dalam potongan: bukan bagian tiket.
    expect(path.contains(const Offset(2, notchY)), isFalse);
    expect(path.contains(const Offset(168, notchY)), isFalse);
    // Sedikit di atas potongan: masih bagian tiket.
    expect(path.contains(const Offset(2, notchY - 14)), isTrue);
  });

  testWidgets('RewardSkeleton berkilau tanpa overflow', (tester) async {
    await tester.pumpWidget(
      _wrap(const SizedBox(width: 360, height: 700, child: RewardSkeleton())),
    );
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byType(ShaderMask), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('masa berlaku katalog mengikuti valid_days tiap voucher', () {
    expect(voucherValidityLabel([30, 30]), 'Berlaku 30 hari');
    expect(voucherValidityLabel([30, 14, 60]), 'Berlaku 14–60 hari');
    expect(voucherValidityLabel(const []), isNull);
  });

  test('syarat pakai voucher: grosir 24 produk dan minimal belanja', () {
    expect(
      voucherUsageNote(kind: 'wholesale', minimumSubtotal: 0),
      'Khusus pesanan grosir B2B (min. 24 produk).',
    );
    expect(
      voucherUsageNote(kind: 'discount', minimumSubtotal: 50000),
      'Minimal belanja Rp 50.000.',
    );
    expect(voucherUsageNote(kind: 'discount', minimumSubtotal: 0), isNull);
  });
}
