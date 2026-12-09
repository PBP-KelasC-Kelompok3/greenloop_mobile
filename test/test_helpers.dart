import 'package:flutter_test/flutter_test.dart';

/// Advance finite frames without waiting for decorative repeating animations.
Future<void> pumpFrames(WidgetTester tester, {int count = 8}) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
