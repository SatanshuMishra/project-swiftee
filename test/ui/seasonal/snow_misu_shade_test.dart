import 'dart:ui' as ui;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_figure_art.dart';

const _frame = Key('frame');
const double _width = 416;
const double _height = 512;
const int _firstRow = 240;
const int _lastRow = 400;
const int _capNear = 8;

void main() {
  testWidgets("the snow-Misu's shade runs unbroken from head to body", (
    tester,
  ) async {
    const colors = SnowArtColors(
      cap: '#FFFFFF',
      shade: '#8090A0',
      edge: '#8090A0',
    );
    final art = snowMisuArt('red', colors);
    tester.view.physicalSize = const Size(_width, _height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: _frame,
            child: SizedBox(
              width: _width,
              height: _height,
              child: Stack(
                children: [
                  for (final svg in [art.base, art.middle])
                    SvgPicture.string(svg, width: _width, height: _height),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    final element = tester.element(find.byKey(_frame));
    final read = await tester.runAsync(() async {
      final image = await captureImage(element);
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      final width = image.width;
      image.dispose();
      return (data!.buffer.asUint8List(), width);
    });
    final (pixels, width) = read!;
    bool nearCap(int x, int y) {
      final i = (y * width + x) * 4;
      return pixels[i + 3] == 255 &&
          255 - pixels[i] <= _capNear &&
          255 - pixels[i + 1] <= _capNear &&
          255 - pixels[i + 2] <= _capNear;
    }

    final edges = <int>[];
    for (var y = _firstRow; y <= _lastRow; y++) {
      var rightmost = -1;
      for (var x = width - 1; x >= 0; x--) {
        if (nearCap(x, y)) {
          rightmost = x;
          break;
        }
      }
      edges.add(rightmost);
    }
    for (var i = 0; i < edges.length; i++) {
      expect(
        edges[i],
        inInclusiveRange(300, 330),
        reason: 'row ${_firstRow + i}',
      );
      if (i > 0) {
        expect(
          (edges[i] - edges[i - 1]).abs(),
          lessThanOrEqualTo(3),
          reason: 'rows ${_firstRow + i - 1} to ${_firstRow + i}',
        );
      }
    }
  });
}
