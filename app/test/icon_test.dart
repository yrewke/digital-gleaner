import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:gleaner_ui/gleaner_ui.dart';

import '../tool/make_icon.dart';

void main() {
  test('Windows ICO contains six PNGs with the full pixel basket', () async {
    const sizes = [16, 24, 32, 48, 64, 256];
    final basket = basketAt(3, null);
    final icon = Uint8List.fromList(makeIcon(basket));
    final data = ByteData.sublistView(icon);
    expect(data.getUint16(0, Endian.little), 0);
    expect(data.getUint16(2, Endian.little), 1);
    expect(data.getUint16(4, Endian.little), sizes.length);

    for (final (index, size) in sizes.indexed) {
      final entry = 6 + index * 16;
      expect(data.getUint8(entry), size % 256);
      expect(data.getUint8(entry + 1), size % 256);
      final length = data.getUint32(entry + 8, Endian.little);
      final offset = data.getUint32(entry + 12, Endian.little);
      expect(icon.sublist(offset, offset + 8), [
        137,
        80,
        78,
        71,
        13,
        10,
        26,
        10,
      ]);
      final codec = await ui.instantiateImageCodec(
        Uint8List.sublistView(icon, offset, offset + length),
      );
      final image = (await codec.getNextFrame()).image;
      expect((image.width, image.height), (size, size));

      if (size == 16) {
        final rgba = (await image.toByteData())!;
        const ink = 0xeef1f4ff;
        const background = 0x05070aff;
        final expected = [
          for (final row in basket)
            for (final pixel in row.codeUnits) pixel == 0x2e ? background : ink,
        ];
        final pixels = [
          for (var i = 0; i < rgba.lengthInBytes; i += 4) rgba.getUint32(i),
        ];
        expect(
          pixels.where((pixel) => pixel == ink).length,
          expected.where((pixel) => pixel == ink).length,
        );
        expect(pixels, expected);
      }
      image.dispose();
      codec.dispose();
    }
  });
}
