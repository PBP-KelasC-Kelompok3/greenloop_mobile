import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:greenloop_mobile/mitra_preview.dart';
import 'package:greenloop_mobile/app/app.dart';

void main() {
  for (final (name, app) in [
    ('app', const GreenLoopApp()),
    ('mitra preview', const MitraPreviewApp()),
  ]) {
    testWidgets('$name does not stretch pages on overscroll', (tester) async {
      await tester.pumpWidget(app);
      final behavior = tester
          .widget<MaterialApp>(find.byType(MaterialApp))
          .scrollBehavior!;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          scrollBehavior: behavior,
          home: ListView(children: const [SizedBox(height: 2000)]),
        ),
      );

      expect(find.byType(StretchingOverscrollIndicator), findsNothing);
      expect(find.byType(GlowingOverscrollIndicator), findsNothing);
    });
  }
}
