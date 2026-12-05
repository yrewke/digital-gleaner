import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final locale in ['en-US', 'ar']) {
    test('$locale F-Droid metadata is complete and within limits', () {
      final root = '../fastlane/metadata/android/$locale';
      for (final name in [
        'title.txt',
        'short_description.txt',
        'full_description.txt',
        'changelogs/1.txt',
      ]) {
        expect(File('$root/$name').readAsStringSync().trim(), isNotEmpty);
      }
      final short = File('$root/short_description.txt').readAsStringSync();
      expect(short.trim().runes.length, lessThanOrEqualTo(80));

      final png = File('$root/images/icon.png').readAsBytesSync();
      final header = ByteData.sublistView(png);
      expect(png.sublist(1, 4), 'PNG'.codeUnits);
      expect((header.getUint32(16), header.getUint32(20)), (512, 512));
    });
  }
}
