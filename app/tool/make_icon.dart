import 'dart:io';

// Run with dart app/tool/make_icon.dart from the repository root.
void main() {
  // Read the canonical full frame without loading the Flutter widget library.
  final source = File.fromUri(
    Platform.script.resolve('../../packages/gleaner_ui/lib/src/basket.dart'),
  ).readAsStringSync();
  final frame = RegExp(r'const _basket = \[([^\]]*)\];').firstMatch(source);
  if (frame == null) throw const FormatException('Missing basket frame');
  final rows = RegExp(r"'([.bg]{16})'")
      .allMatches(frame[1]!)
      .map((match) => match[1]!)
      .toList();

  File.fromUri(
    Platform.script.resolve('../windows/runner/resources/app_icon.ico'),
  ).writeAsBytesSync(makeIcon(rows));

  final png = makePng(rows, 512);
  for (final locale in ['en-US', 'ar']) {
    File.fromUri(
        Platform.script.resolve(
          '../../fastlane/metadata/android/$locale/images/icon.png',
        ),
      )
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(png);
  }
}

List<int> makeIcon(List<String> rows) {
  if (rows.length != 16 || rows.any((row) => row.length != 16)) {
    throw const FormatException('Expected a 16 by 16 basket frame');
  }

  const sizes = [16, 24, 32, 48, 64, 256];
  final directory = <int>[0, 0, 1, 0, sizes.length, 0];
  final images = <int>[];
  for (final size in sizes) {
    final png = makePng(rows, size);
    final dimension = size % 256; // ICO encodes 256 as zero.
    directory.addAll([
      dimension, dimension, 0, 0,
      1, 0, // Color planes.
      32, 0, // Bits per pixel.
      ..._littleEndian32(png.length),
      ..._littleEndian32(6 + 16 * sizes.length + images.length),
    ]);
    images.addAll(png);
  }
  return [...directory, ...images];
}

List<int> makePng(List<String> rows, int size) {
  const ink = [0xee, 0xf1, 0xf4, 0xff];
  const background = [0x05, 0x07, 0x0a, 0xff];
  final scale = size ~/ 16;
  final margin = (size - scale * 16) ~/ 2;
  final edge = size - margin;
  final scanlines = <int>[];
  for (var y = 0; y < size; y++) {
    scanlines.add(0); // PNG filter: none.
    for (var x = 0; x < size; x++) {
      final inside = x >= margin && x < edge && y >= margin && y < edge;
      scanlines.addAll(
        inside && rows[(y - margin) ~/ scale][(x - margin) ~/ scale] != '.'
            ? ink
            : background,
      );
    }
  }
  return [
    137, 80, 78, 71, 13, 10, 26, 10, // PNG signature.
    ..._chunk('IHDR', [
      ..._littleEndian32(size).reversed,
      ..._littleEndian32(size).reversed,
      8,
      6,
      0,
      0,
      0, // 8-bit RGBA, default compression and filter, no interlace.
    ]),
    ..._chunk('IDAT', ZLibEncoder().convert(scanlines)),
    ..._chunk('IEND', const []),
  ];
}

List<int> _chunk(String type, List<int> bytes) {
  final payload = [...type.codeUnits, ...bytes];
  var crc = 0xffffffff;
  for (final byte in payload) {
    crc ^= byte;
    for (var bit = 0; bit < 8; bit++) {
      crc = (crc >>> 1) ^ (crc.isOdd ? 0xedb88320 : 0);
    }
  }
  return [
    ..._littleEndian32(bytes.length).reversed,
    ...payload,
    ..._littleEndian32(crc ^ 0xffffffff).reversed,
  ];
}

List<int> _littleEndian32(int value) => [
  for (var shift = 0; shift < 32; shift += 8) (value >>> shift) & 0xff,
];
