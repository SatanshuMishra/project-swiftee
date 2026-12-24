import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_layers.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_palette.dart';

const double _pixelRatio = 2;
const int _closeEnough = 12;

void main() {
  for (final brightness in Brightness.values) {
    test(
      'flakes look the same computed and drawn, ${brightness.name}',
      () async {
        final palette = SnowPalette.of(brightness, const Color(0xFF6A4C93));
        final atlas = FlakeAtlas.build(palette, _pixelRatio);
        addTearDown(atlas.dispose);
        final data = await atlas.image.toByteData();
        final drawn = data!.buffer.asUint8List();

        final computed = FlakeAtlas.pixelsOf(palette, atlas.cell.toInt());

        expect(computed, hasLength(drawn.length));
        expect(computed.where((byte) => byte > 200), isNotEmpty);
        final apart = [
          for (var i = 0; i < drawn.length; i++) (drawn[i] - computed[i]).abs(),
        ];
        expect(apart.reduce(max), lessThanOrEqualTo(_closeEnough));
        expect(apart.reduce((a, b) => a + b) / apart.length, lessThan(1));
      },
    );
  }
}
