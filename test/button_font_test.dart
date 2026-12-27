import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `textStyle` pada tombol menggantikan gaya tema, bukan menambahkannya.
/// Tanpa fontFamily, tulisan tombol kembali ke huruf bawaan HP.
void main() {
  test('textStyle tombol selalu menyebut font aplikasi', () {
    final missing = <String>[];
    for (final file in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      for (final match in RegExp(
        r'textStyle:\s*(?:const\s+)?TextStyle\(([^()]*)',
      ).allMatches(source)) {
        if (!match.group(1)!.contains('fontFamily')) missing.add(file.path);
      }
    }
    expect(missing, isEmpty);
  });
}
